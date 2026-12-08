-- =============================================================================
-- BookNest Public Reader Profile (MyAnimeList-Style) Additive Migration
-- =============================================================================

-- 1. Add public reader handle, bio, and visibility columns to public.profiles.
alter table public.profiles
  add column if not exists username text unique,
  add column if not exists bio text not null default '',
  add column if not exists is_public boolean not null default true;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profiles_username_format'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_username_format
      check (username is null or username ~ '^[a-z0-9][a-z0-9_-]{2,31}$');
  end if;
end $$;

-- 2. Backfill unique clean usernames for existing profiles.
update public.profiles
set username = case
  when lower(email) = 'admin@booknest.app' then 'booknest-admin'
  else left(
    coalesce(
      nullif(regexp_replace(lower(split_part(email, '@', 1)), '[^a-z0-9_-]+', '-', 'g'), ''),
      'reader'
    ),
    20
  ) || '-' || substr(replace(id::text, '-', ''), 1, 6)
end
where username is null or trim(username) = '';

-- 3. Public-facing profile projection (contains NO private email addresses).
create table if not exists public.public_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  username text unique not null,
  display_name text not null default 'Reader',
  bio text not null default '',
  avatar_url text not null default '',
  annual_reading_goal integer not null default 24,
  is_public boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists public_profiles_username_idx
  on public.public_profiles (lower(username));

alter table public.public_profiles enable row level security;

drop policy if exists "public_profiles_select_visible" on public.public_profiles;
create policy "public_profiles_select_visible" on public.public_profiles
  for select to anon, authenticated
  using (is_public = true or (select auth.uid()) = user_id);

-- 4. Keep public.public_profiles synchronized whenever public.profiles changes.
create or replace function private.booknest_sync_public_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_username text;
begin
  v_username := coalesce(
    nullif(lower(trim(new.username)), ''),
    left(
      coalesce(
        nullif(regexp_replace(lower(split_part(coalesce(new.email, ''), '@', 1)), '[^a-z0-9_-]+', '-', 'g'), ''),
        'reader'
      ),
      20
    ) || '-' || substr(replace(new.id::text, '-', ''), 1, 6)
  );

  insert into public.public_profiles (
    user_id,
    username,
    display_name,
    bio,
    avatar_url,
    annual_reading_goal,
    is_public,
    created_at,
    updated_at
  ) values (
    new.id,
    v_username,
    coalesce(nullif(trim(new.display_name), ''), 'Reader'),
    coalesce(new.bio, ''),
    coalesce(new.avatar_url, ''),
    coalesce(new.annual_reading_goal, 24),
    coalesce(new.is_public, true),
    coalesce(new.created_at, now()),
    now()
  )
  on conflict (user_id) do update
  set
    username = excluded.username,
    display_name = excluded.display_name,
    bio = excluded.bio,
    avatar_url = excluded.avatar_url,
    annual_reading_goal = excluded.annual_reading_goal,
    is_public = excluded.is_public,
    updated_at = now();

  return new;
end;
$$;

revoke all on function private.booknest_sync_public_profile() from public, anon, authenticated;

drop trigger if exists booknest_sync_public_profile_trg on public.profiles;
create trigger booknest_sync_public_profile_trg
  after insert or update on public.profiles
  for each row execute function private.booknest_sync_public_profile();

-- Backfill existing profiles into public.public_profiles.
insert into public.public_profiles (
  user_id,
  username,
  display_name,
  bio,
  avatar_url,
  annual_reading_goal,
  is_public,
  created_at,
  updated_at
)
select
  p.id,
  coalesce(nullif(lower(trim(p.username)), ''), 'reader-' || substr(replace(p.id::text, '-', ''), 1, 6)),
  coalesce(nullif(trim(p.display_name), ''), 'Reader'),
  coalesce(p.bio, ''),
  coalesce(p.avatar_url, ''),
  coalesce(p.annual_reading_goal, 24),
  coalesce(p.is_public, true),
  coalesce(p.created_at, now()),
  now()
from public.profiles p
on conflict (user_id) do update
set
  username = excluded.username,
  display_name = excluded.display_name,
  bio = excluded.bio,
  avatar_url = excluded.avatar_url,
  annual_reading_goal = excluded.annual_reading_goal,
  is_public = excluded.is_public,
  updated_at = now();

-- 5. Update new-user trigger so future signups receive a clean public username slug.
create or replace function private.booknest_handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_display_name text;
  v_goal int;
  v_base_slug text;
  v_username text;
begin
  v_display_name := coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), 'Reader');
  begin
    v_goal := coalesce((new.raw_user_meta_data->>'annual_reading_goal')::int, 24);
  exception when others then
    v_goal := 24;
  end;
  if v_goal < 1 or v_goal > 1000 then
    v_goal := 24;
  end if;

  v_base_slug := coalesce(
    nullif(regexp_replace(lower(split_part(coalesce(new.email, ''), '@', 1)), '[^a-z0-9_-]+', '-', 'g'), ''),
    'reader'
  );
  v_base_slug := trim(both '-_' from left(v_base_slug, 20));
  if v_base_slug = '' then
    v_base_slug := 'reader';
  end if;
  v_username := v_base_slug || '-' || substr(replace(new.id::text, '-', ''), 1, 6);

  insert into public.profiles (id, email, display_name, annual_reading_goal, username, bio, is_public)
  values (new.id, coalesce(new.email, ''), v_display_name, v_goal, v_username, '', true)
  on conflict (id) do nothing;

  insert into public.shelves (user_id, shelf_name, is_default, system_status, sort_order)
  values
    (new.id, 'Currently Reading', true, 'CURRENTLY_READING', 1),
    (new.id, 'Want to Read', true, 'WANT_TO_READ', 2),
    (new.id, 'Completed', true, 'COMPLETED', 3)
  on conflict (user_id, shelf_name) do nothing;

  return new;
end;
$$;

revoke all on function private.booknest_handle_new_user() from public, anon, authenticated;

-- 6. Additive SELECT RLS policies allowing anonymous/authenticated visitors to read
--    books, reviews, and reading_sessions ONLY for profiles marked is_public = true.
drop policy if exists "books_select_public_profile" on public.books;
create policy "books_select_public_profile" on public.books
  for select to anon, authenticated
  using (
    exists (
      select 1
      from public.public_profiles pp
      where pp.user_id = books.user_id
        and pp.is_public = true
    )
  );

drop policy if exists "reviews_select_public_profile" on public.reviews;
create policy "reviews_select_public_profile" on public.reviews
  for select to anon, authenticated
  using (
    exists (
      select 1
      from public.public_profiles pp
      where pp.user_id = reviews.user_id
        and pp.is_public = true
    )
  );

drop policy if exists "reading_sessions_select_public_profile" on public.reading_sessions;
create policy "reading_sessions_select_public_profile" on public.reading_sessions
  for select to anon, authenticated
  using (
    exists (
      select 1
      from public.public_profiles pp
      where pp.user_id = reading_sessions.user_id
        and pp.is_public = true
    )
  );

-- Seed showcase bio for booknest-admin.
update public.profiles
set bio = 'Personal software architecture, distributed systems, and deliberate habit library.'
where lower(email) = 'admin@booknest.app'
  and coalesce(bio, '') = '';
