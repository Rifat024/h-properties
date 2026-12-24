-- ============================================================
--  H. Properties — Supabase setup
--  Run this once in your Supabase project:
--  Supabase Dashboard -> SQL Editor -> New query -> paste -> Run
-- ============================================================

-- Admins -------------------------------------------------------
-- Being signed in is not enough: only users listed here can manage the site.
-- After creating a login (Authentication -> Users), add it with:
--   insert into public.admins (user_id)
--   select id from auth.users where email = 'you@example.com';
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admins enable row level security;

create or replace function public.is_admin() returns boolean
  language sql stable security definer set search_path = ''
  as $$ select exists (select 1 from public.admins where user_id = auth.uid()) $$;

-- 1) Posts table -------------------------------------------------
create table if not exists public.posts (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz,
  title       text not null,
  body        text,
  link        text,
  images      jsonb not null default '[]'::jsonb
);

alter table public.posts enable row level security;

-- Everyone (visitors) can READ posts
drop policy if exists "posts public read" on public.posts;
create policy "posts public read"
  on public.posts for select
  to anon, authenticated
  using (true);

-- Only logged-in admins can create / edit / delete
drop policy if exists "posts admin write" on public.posts;
create policy "posts admin write"
  on public.posts for all
  to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- 2) Image storage bucket ---------------------------------------
insert into storage.buckets (id, name, public)
values ('post-images', 'post-images', true)
on conflict (id) do nothing;

-- Everyone can view images
drop policy if exists "post-images public read" on storage.objects;
create policy "post-images public read"
  on storage.objects for select
  to anon, authenticated
  using (bucket_id = 'post-images');

-- Only logged-in admins can upload / change / delete images
drop policy if exists "post-images admin write" on storage.objects;
create policy "post-images admin write"
  on storage.objects for all
  to authenticated
  using (bucket_id = 'post-images' and public.is_admin())
  with check (bucket_id = 'post-images' and public.is_admin());

-- ============================================================
--  After running this:
--  - Authentication -> Users -> "Add user" -> create your admin
--    login (email + password), then add it to public.admins (see top).
--    Use it to log into /admin.html
--  - Authentication -> Sign In / Providers -> turn off new user signups
--  - Put your Project URL + anon key into config.js
-- ============================================================
