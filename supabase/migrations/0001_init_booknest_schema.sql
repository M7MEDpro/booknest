-- BookNest Personal Reading & Library Management System Schema
-- Strictly additive DDL for profiles, shelves, books, book_shelves, reading_sessions, and reviews.

create schema if not exists private;

-- 1. User Profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null default '',
  display_name text not null default 'Reader',
  annual_reading_goal int not null default 24 check (annual_reading_goal > 0 and annual_reading_goal <= 1000),
  avatar_url text not null default '',
  theme_mode text not null default 'system' check (theme_mode in ('system', 'light', 'dark')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Shelves (System defaults + Custom user taxonomies)
create table if not exists public.shelves (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  shelf_name text not null,
  is_default boolean not null default false,
  system_status text check (system_status in ('WANT_TO_READ', 'CURRENTLY_READING', 'COMPLETED')),
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  unique (user_id, shelf_name)
);

-- 3. Books Catalog
create table if not exists public.books (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  author text not null,
  isbn text not null default '',
  total_pages int not null check (total_pages > 0),
  current_page int not null default 0 check (current_page >= 0 and current_page <= total_pages),
  cover_url text not null default '',
  shelf_status text not null default 'WANT_TO_READ' check (shelf_status in ('WANT_TO_READ', 'CURRENTLY_READING', 'COMPLETED')),
  genre text not null default 'General',
  publication_year int,
  publisher text not null default '',
  description text not null default '',
  rating numeric(2,1) not null default 0.0 check (rating >= 0 and rating <= 5),
  completed_at timestamptz,
  last_read_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 4. Custom Shelf <-> Book Join Table
create table if not exists public.book_shelves (
  book_id uuid not null references public.books(id) on delete cascade,
  shelf_id uuid not null references public.shelves(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  added_at timestamptz not null default now(),
  primary key (book_id, shelf_id)
);

-- 5. Reading Sessions
create table if not exists public.reading_sessions (
  id uuid primary key default gen_random_uuid(),
  book_id uuid not null references public.books(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  session_date timestamptz not null default now(),
  start_page int not null check (start_page >= 0),
  end_page int not null check (end_page >= 0),
  duration_minutes int not null default 0 check (duration_minutes >= 0),
  notes text not null default '',
  created_at timestamptz not null default now()
);

-- 6. Book Reviews & Memorable Quotes
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  book_id uuid not null unique references public.books(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  star_rating int not null check (star_rating between 1 and 5),
  review_text text not null default '',
  quotes jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Indexes for Foreign Keys & RLS predicates
create index if not exists books_user_id_idx on public.books (user_id);
create index if not exists books_user_status_idx on public.books (user_id, shelf_status);
create index if not exists books_user_last_read_idx on public.books (user_id, last_read_at desc);
create index if not exists shelves_user_id_idx on public.shelves (user_id);
create index if not exists book_shelves_user_id_idx on public.book_shelves (user_id);
create index if not exists book_shelves_shelf_id_idx on public.book_shelves (shelf_id);
create index if not exists reading_sessions_user_date_idx on public.reading_sessions (user_id, session_date desc);
create index if not exists reading_sessions_book_id_idx on public.reading_sessions (book_id);
create index if not exists reviews_user_id_idx on public.reviews (user_id);

-- Explicit Grants for authenticated role
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert, update, delete on public.shelves to authenticated;
grant select, insert, update, delete on public.books to authenticated;
grant select, insert, update, delete on public.book_shelves to authenticated;
grant select, insert, update, delete on public.reading_sessions to authenticated;
grant select, insert, update, delete on public.reviews to authenticated;

-- Enable Row Level Security
alter table public.profiles enable row level security;
alter table public.shelves enable row level security;
alter table public.books enable row level security;
alter table public.book_shelves enable row level security;
alter table public.reading_sessions enable row level security;
alter table public.reviews enable row level security;

-- RLS Policies: profiles
create policy "profiles_select_own" on public.profiles
  for select to authenticated
  using ((select auth.uid()) = id);

create policy "profiles_insert_own" on public.profiles
  for insert to authenticated
  with check ((select auth.uid()) = id);

create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

create policy "profiles_delete_own" on public.profiles
  for delete to authenticated
  using ((select auth.uid()) = id);

-- RLS Policies: shelves
create policy "shelves_select_own" on public.shelves
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "shelves_insert_own" on public.shelves
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "shelves_update_own" on public.shelves
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "shelves_delete_own" on public.shelves
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS Policies: books
create policy "books_select_own" on public.books
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "books_insert_own" on public.books
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "books_update_own" on public.books
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "books_delete_own" on public.books
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS Policies: book_shelves
create policy "book_shelves_select_own" on public.book_shelves
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "book_shelves_insert_own" on public.book_shelves
  for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.books b
      where b.id = book_id and b.user_id = (select auth.uid())
    )
    and exists (
      select 1 from public.shelves s
      where s.id = shelf_id and s.user_id = (select auth.uid())
    )
  );

create policy "book_shelves_update_own" on public.book_shelves
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.books b
      where b.id = book_id and b.user_id = (select auth.uid())
    )
    and exists (
      select 1 from public.shelves s
      where s.id = shelf_id and s.user_id = (select auth.uid())
    )
  );

create policy "book_shelves_delete_own" on public.book_shelves
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS Policies: reading_sessions
create policy "reading_sessions_select_own" on public.reading_sessions
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "reading_sessions_insert_own" on public.reading_sessions
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "reading_sessions_update_own" on public.reading_sessions
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "reading_sessions_delete_own" on public.reading_sessions
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS Policies: reviews
create policy "reviews_select_own" on public.reviews
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "reviews_insert_own" on public.reviews
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "reviews_update_own" on public.reviews
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "reviews_delete_own" on public.reviews
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- Private schema trigger for provisioning new BookNest user profiles & default shelves
create or replace function private.booknest_handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_display_name text;
  v_goal int;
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

  insert into public.profiles (id, email, display_name, annual_reading_goal)
  values (new.id, coalesce(new.email, ''), v_display_name, v_goal)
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

drop trigger if exists booknest_on_auth_user_created on auth.users;
create trigger booknest_on_auth_user_created
  after insert on auth.users
  for each row execute function private.booknest_handle_new_user();

-- ACID Progress Logging RPC (CFG n15)
create or replace function public.log_reading_progress(
  p_book_id uuid,
  p_new_page int,
  p_duration_minutes int default 0,
  p_notes text default ''
)
returns public.books
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid;
  v_book public.books;
  v_updated public.books;
  v_new_status text;
  v_completed_at timestamptz;
begin
  v_uid := (select auth.uid());
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select * into v_book
  from public.books
  where id = p_book_id and user_id = v_uid
  for update;

  if not found then
    raise exception 'Book not found or access denied';
  end if;

  if p_new_page < 0 or p_new_page > v_book.total_pages then
    raise exception 'Page % out of valid range 0..%', p_new_page, v_book.total_pages;
  end if;

  if p_new_page = v_book.total_pages then
    v_new_status := 'COMPLETED';
    v_completed_at := coalesce(v_book.completed_at, now());
  else
    v_new_status := 'CURRENTLY_READING';
    v_completed_at := null;
  end if;

  update public.books
  set
    current_page = p_new_page,
    shelf_status = v_new_status,
    completed_at = v_completed_at,
    last_read_at = now(),
    updated_at = now()
  where id = p_book_id and user_id = v_uid
  returning * into v_updated;

  insert into public.reading_sessions (
    book_id,
    user_id,
    session_date,
    start_page,
    end_page,
    duration_minutes,
    notes
  ) values (
    p_book_id,
    v_uid,
    now(),
    v_book.current_page,
    p_new_page,
    greatest(coalesce(p_duration_minutes, 0), 0),
    coalesce(p_notes, '')
  );

  return v_updated;
end;
$$;

grant execute on function public.log_reading_progress(uuid, int, int, text) to authenticated;

-- Enable Realtime on BookNest tables
do $$
declare
  t text;
begin
  foreach t in array array['profiles', 'shelves', 'books', 'book_shelves', 'reading_sessions', 'reviews']
  loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object then
      null;
    end;
  end loop;
end $$;
