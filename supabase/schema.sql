create extension if not exists "pgcrypto";

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null,
  email text,
  created_at timestamptz not null default now()
);

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  brand text not null,
  model text not null,
  location text not null,
  description text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.post_media (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  storage_path text not null,
  media_type text not null check (media_type in ('image', 'video')),
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.clubs (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  brand text not null,
  model text not null,
  creator_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.club_members (
  club_id uuid not null references public.clubs(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (club_id, user_id)
);

alter table public.profiles enable row level security;
alter table public.posts enable row level security;
alter table public.post_media enable row level security;
alter table public.clubs enable row level security;
alter table public.club_members enable row level security;

create policy "profiles are readable"
on public.profiles for select
to authenticated
using (true);

create policy "users can insert their profile"
on public.profiles for insert
to authenticated
with check (auth.uid() = id);

create policy "users can update their profile"
on public.profiles for update
to authenticated
using (auth.uid() = id)
with check (auth.uid() = id);

create policy "posts are readable"
on public.posts for select
to authenticated
using (true);

create policy "users can create posts"
on public.posts for insert
to authenticated
with check (auth.uid() = user_id);

create policy "users can delete own posts"
on public.posts for delete
to authenticated
using (auth.uid() = user_id);

create policy "post media is readable"
on public.post_media for select
to authenticated
using (true);

create policy "users can add media to own posts"
on public.post_media for insert
to authenticated
with check (
  exists (
    select 1 from public.posts
    where posts.id = post_media.post_id
    and posts.user_id = auth.uid()
  )
);

create policy "users can delete media from own posts"
on public.post_media for delete
to authenticated
using (
  exists (
    select 1 from public.posts
    where posts.id = post_media.post_id
    and posts.user_id = auth.uid()
  )
);

create policy "clubs are readable"
on public.clubs for select
to authenticated
using (true);

create policy "users can create clubs"
on public.clubs for insert
to authenticated
with check (auth.uid() = creator_id);

create policy "club members are readable"
on public.club_members for select
to authenticated
using (true);

create policy "users can join clubs"
on public.club_members for insert
to authenticated
with check (auth.uid() = user_id);

create policy "users can leave clubs"
on public.club_members for delete
to authenticated
using (auth.uid() = user_id);

insert into storage.buckets (id, name, public)
values ('post-media', 'post-media', true)
on conflict (id) do nothing;

create policy "post media files are public"
on storage.objects for select
to authenticated
using (bucket_id = 'post-media');

create policy "users can upload post media files"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'post-media'
  and owner = auth.uid()
);

create policy "users can delete own post media files"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'post-media'
  and owner = auth.uid()
);
