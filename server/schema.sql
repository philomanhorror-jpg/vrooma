create extension if not exists "pgcrypto";

create table if not exists public.app_users (
  id uuid primary key default gen_random_uuid(),
  username text not null unique,
  email text not null unique,
  password_hash text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.app_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.app_users(id) on delete cascade,
  brand text not null,
  model text not null,
  location text not null,
  description text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.app_post_media (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.app_posts(id) on delete cascade,
  storage_path text not null,
  media_type text not null check (media_type in ('image', 'video')),
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.app_clubs (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  brand text not null,
  model text not null,
  creator_id uuid not null references public.app_users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.app_club_members (
  club_id uuid not null references public.app_clubs(id) on delete cascade,
  user_id uuid not null references public.app_users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (club_id, user_id)
);

alter table public.app_users enable row level security;
alter table public.app_posts enable row level security;
alter table public.app_post_media enable row level security;
alter table public.app_clubs enable row level security;
alter table public.app_club_members enable row level security;

insert into storage.buckets (id, name, public)
values ('post-media', 'post-media', true)
on conflict (id) do nothing;
