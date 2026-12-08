-- Fix HTTP 403 (42501: permission denied for table public_profiles) for signed-in users
-- and anonymous /u/:username public profile visitors. RLS continues to enforce privacy.
grant usage on schema public to anon, authenticated;
grant select on public.public_profiles to anon, authenticated;
grant select on public.books to anon, authenticated;
grant select on public.reviews to anon, authenticated;
grant select on public.reading_sessions to anon, authenticated;
