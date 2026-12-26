-- Run this script in Supabase SQL Editor for a new project.
create extension if not exists pgcrypto;

create table if not exists public.administrators (
  user_id uuid primary key references auth.users(id) on delete cascade
);

create table if not exists public.formations (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 2 and 120),
  description text not null check (char_length(btrim(description)) between 2 and 5000),
  duration text not null default '',
  price text not null default '',
  schedule text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 2 and 160),
  description text not null check (char_length(btrim(description)) between 2 and 5000),
  image_url text not null default '',
  project_url text not null default '',
  published boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.contact_messages (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 2 and 100),
  email text not null check (char_length(email) <= 254 and email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'),
  message text not null check (char_length(btrim(message)) between 10 and 5000),
  created_at timestamptz not null default now()
);

create table if not exists public.enrollments (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 2 and 100),
  email text not null check (char_length(email) <= 254 and email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'),
  phone text not null default '' check (char_length(phone) <= 40),
  formation_id uuid not null references public.formations(id) on delete restrict,
  created_at timestamptz not null default now()
);

create or replace function public.is_administrator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.administrators
    where user_id = (select auth.uid())
  );
$$;

revoke all on function public.is_administrator() from public;
grant execute on function public.is_administrator() to anon, authenticated;

alter table public.administrators enable row level security;
alter table public.formations enable row level security;
alter table public.projects enable row level security;
alter table public.contact_messages enable row level security;
alter table public.enrollments enable row level security;

drop policy if exists "Admins can read administrator records" on public.administrators;
create policy "Admins can read administrator records"
  on public.administrators for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Public can read active formations" on public.formations;
create policy "Public can read active formations"
  on public.formations for select to anon, authenticated
  using (active or (select public.is_administrator()));
drop policy if exists "Admins manage formations" on public.formations;
create policy "Admins manage formations"
  on public.formations for all to authenticated
  using ((select public.is_administrator()))
  with check ((select public.is_administrator()));

drop policy if exists "Public can read published projects" on public.projects;
create policy "Public can read published projects"
  on public.projects for select to anon, authenticated
  using (published or (select public.is_administrator()));
drop policy if exists "Admins manage projects" on public.projects;
create policy "Admins manage projects"
  on public.projects for all to authenticated
  using ((select public.is_administrator()))
  with check ((select public.is_administrator()));

drop policy if exists "Public can submit contact messages" on public.contact_messages;
create policy "Public can submit contact messages"
  on public.contact_messages for insert to anon, authenticated
  with check (
    char_length(btrim(name)) between 2 and 100
    and char_length(btrim(message)) between 10 and 5000
    and char_length(email) <= 254
    and email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
  );
drop policy if exists "Admins manage contact messages" on public.contact_messages;
create policy "Admins manage contact messages"
  on public.contact_messages for all to authenticated
  using ((select public.is_administrator()))
  with check ((select public.is_administrator()));

drop policy if exists "Public can submit enrollments" on public.enrollments;
create policy "Public can submit enrollments"
  on public.enrollments for insert to anon, authenticated
  with check (
    char_length(btrim(name)) between 2 and 100
    and char_length(email) <= 254
    and email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
    and char_length(phone) <= 40
    and exists (
      select 1 from public.formations
      where formations.id = formation_id and formations.active
    )
  );
drop policy if exists "Admins manage enrollments" on public.enrollments;
create policy "Admins manage enrollments"
  on public.enrollments for all to authenticated
  using ((select public.is_administrator()))
  with check ((select public.is_administrator()));

grant select on public.formations, public.projects to anon, authenticated;
grant insert on public.contact_messages, public.enrollments to anon, authenticated;
grant select, insert, update, delete on public.formations, public.projects to authenticated;
grant select, delete on public.contact_messages, public.enrollments to authenticated;
grant select on public.administrators to authenticated;

insert into storage.buckets (id, name, public)
values ('project-images', 'project-images', true)
on conflict (id) do update
set public = true, file_size_limit = 5242880,
    allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif'];

drop policy if exists "Public can view project images" on storage.objects;
create policy "Public can view project images"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'project-images');
drop policy if exists "Admins upload project images" on storage.objects;
create policy "Admins upload project images"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'project-images' and (select public.is_administrator()));
drop policy if exists "Admins update project images" on storage.objects;
create policy "Admins update project images"
  on storage.objects for update to authenticated
  using (bucket_id = 'project-images' and (select public.is_administrator()))
  with check (bucket_id = 'project-images' and (select public.is_administrator()));
drop policy if exists "Admins delete project images" on storage.objects;
create policy "Admins delete project images"
  on storage.objects for delete to authenticated
  using (bucket_id = 'project-images' and (select public.is_administrator()));

-- After creating the administrator's account in Supabase Auth, run:
-- insert into public.administrators (user_id)
-- select id from auth.users where email = 'YOUR_ADMIN_EMAIL';
