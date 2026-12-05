-- Zyanamprem database schema for Supabase PostgreSQL
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  display_name text,
  role text not null default 'user' check (role in ('user','owner')),
  account_type text not null default 'standard',
  request_limit integer not null default 20 check (request_limit >= 0),
  used_requests integer not null default 0 check (used_requests >= 0),
  referral_code text unique default upper(substr(encode(gen_random_bytes(8),'hex'),1,10)),
  referred_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.activity_logs (
  id bigint generated always as identity primary key,
  user_id uuid references public.profiles(id) on delete set null,
  action text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  is_published boolean not null default false,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.redeem_codes (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  limit_amount integer not null default 0 check (limit_amount >= 0),
  max_uses integer not null default 1 check (max_uses > 0),
  used_count integer not null default 0,
  expires_at timestamptz,
  is_active boolean not null default true,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table if not exists public.redeem_claims (
  id uuid primary key default gen_random_uuid(),
  redeem_code_id uuid not null references public.redeem_codes(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  claimed_at timestamptz not null default now(),
  unique(redeem_code_id,user_id)
);

create table if not exists public.feature_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete set null,
  title text not null,
  description text not null,
  status text not null default 'pending' check (status in ('pending','reviewing','approved','rejected','completed')),
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.processing_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  media_type text not null check (media_type in ('photo','video')),
  status text not null default 'queued' check (status in ('queued','processing','completed','failed')),
  input_path text,
  output_url text,
  credits_used integer not null default 10,
  error_message text,
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create table if not exists public.site_settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_by uuid references public.profiles(id),
  updated_at timestamptz not null default now()
);

-- Create a profile automatically after a successful Supabase Auth signup.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles (id, username, display_name)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data->>'username',''), split_part(new.email,'@',1)),
    coalesce(nullif(new.raw_user_meta_data->>'display_name',''), split_part(new.email,'@',1))
  ) on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.is_owner()
returns boolean language sql stable security definer set search_path = public
as $$ select exists(select 1 from public.profiles where id = auth.uid() and role = 'owner'); $$;

alter table public.profiles enable row level security;
alter table public.activity_logs enable row level security;
alter table public.announcements enable row level security;
alter table public.redeem_codes enable row level security;
alter table public.redeem_claims enable row level security;
alter table public.feature_requests enable row level security;
alter table public.processing_history enable row level security;
alter table public.site_settings enable row level security;

-- Profiles: users can read/update their own non-privileged profile fields.
drop policy if exists "profiles select self or owner" on public.profiles;
create policy "profiles select self or owner" on public.profiles for select to authenticated
using (id = auth.uid() or public.is_owner());
drop policy if exists "profiles update self" on public.profiles;
create policy "profiles update self" on public.profiles for update to authenticated
using (id = auth.uid()) with check (id = auth.uid() and role = 'user');

-- Logs are private to owner; inserts are restricted to own account.
drop policy if exists "logs insert own" on public.activity_logs;
create policy "logs insert own" on public.activity_logs for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "logs read owner" on public.activity_logs;
create policy "logs read owner" on public.activity_logs for select to authenticated using (public.is_owner());

-- Public published announcements; owner manages all announcements.
drop policy if exists "published announcements readable" on public.announcements;
create policy "published announcements readable" on public.announcements for select to anon, authenticated using (is_published or public.is_owner());
drop policy if exists "owner manages announcements" on public.announcements;
create policy "owner manages announcements" on public.announcements for all to authenticated using (public.is_owner()) with check (public.is_owner());

-- Redeem catalog is not directly writable by users; owner manages it.
drop policy if exists "owner manages redeem codes" on public.redeem_codes;
create policy "owner manages redeem codes" on public.redeem_codes for all to authenticated using (public.is_owner()) with check (public.is_owner());
drop policy if exists "users read own claims" on public.redeem_claims;
create policy "users read own claims" on public.redeem_claims for select to authenticated using (user_id = auth.uid() or public.is_owner());

-- Feature requests: users submit/read their own; owner can moderate.
drop policy if exists "requests read own or owner" on public.feature_requests;
create policy "requests read own or owner" on public.feature_requests for select to authenticated using (user_id = auth.uid() or public.is_owner());
drop policy if exists "requests insert own" on public.feature_requests;
create policy "requests insert own" on public.feature_requests for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "owner updates requests" on public.feature_requests;
create policy "owner updates requests" on public.feature_requests for update to authenticated using (public.is_owner()) with check (public.is_owner());

-- Processing history: users read own jobs; server/owner handles job updates.
drop policy if exists "history read own or owner" on public.processing_history;
create policy "history read own or owner" on public.processing_history for select to authenticated using (user_id = auth.uid() or public.is_owner());
drop policy if exists "history insert own" on public.processing_history;
create policy "history insert own" on public.processing_history for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "owner manages history" on public.processing_history;
create policy "owner manages history" on public.processing_history for update to authenticated using (public.is_owner()) with check (public.is_owner());

-- Site settings: readable to everyone; only owner can edit.
drop policy if exists "site settings readable" on public.site_settings;
create policy "site settings readable" on public.site_settings for select to anon, authenticated using (true);
drop policy if exists "owner manages site settings" on public.site_settings;
create policy "owner manages site settings" on public.site_settings for all to authenticated using (public.is_owner()) with check (public.is_owner());

-- Storage bucket for profile photos, banners and generated media.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('zyanamprem-media','zyanamprem-media',false,209715200,array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime','video/webm'])
on conflict (id) do nothing;

-- Storage policies: users can access their own user folder; owner can access all.
drop policy if exists "media read own or owner" on storage.objects;
create policy "media read own or owner" on storage.objects for select to authenticated
using (bucket_id = 'zyanamprem-media' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_owner()));
drop policy if exists "media upload own folder" on storage.objects;
create policy "media upload own folder" on storage.objects for insert to authenticated
with check (bucket_id = 'zyanamprem-media' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "media delete own or owner" on storage.objects;
create policy "media delete own or owner" on storage.objects for delete to authenticated
using (bucket_id = 'zyanamprem-media' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_owner()));

-- Realtime global chat messages. Enable Realtime for this table in Supabase if live updates are desired.
create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  message text not null check (char_length(message) between 1 and 1000),
  created_at timestamptz not null default now()
);
alter table public.chat_messages enable row level security;
drop policy if exists "chat messages readable by signed in users" on public.chat_messages;
create policy "chat messages readable by signed in users" on public.chat_messages for select to authenticated using (true);
drop policy if exists "users send own chat messages" on public.chat_messages;
create policy "users send own chat messages" on public.chat_messages for insert to authenticated with check (user_id = auth.uid());

-- Public dashboard: anonymous requests are submitted through the server API.
alter table public.feature_requests alter column user_id drop not null;
drop policy if exists "requests insert own" on public.feature_requests;


-- Public guest Global Chat. API uses the server-only Supabase key.
create table if not exists public.global_chat (
  id bigint generated always as identity primary key,
  display_name text,
  message text,
  created_at timestamptz default now()
);
-- Upgrade an existing global_chat table if it was created by an earlier version.
alter table public.global_chat add column if not exists display_name text;
alter table public.global_chat add column if not exists message text;
alter table public.global_chat add column if not exists created_at timestamptz default now();
update public.global_chat set display_name = 'Guest' where display_name is null;
update public.global_chat set message = '' where message is null;
update public.global_chat set created_at = now() where created_at is null;
alter table public.global_chat alter column display_name set default 'Guest';
alter table public.global_chat alter column display_name set not null;
alter table public.global_chat alter column message set not null;
alter table public.global_chat alter column created_at set default now();
-- Older chat schema may have required an authenticated user_id; guest chat does not.
do $$ begin
  if exists (select 1 from information_schema.columns where table_schema='public' and table_name='global_chat' and column_name='user_id') then
    alter table public.global_chat alter column user_id drop not null;
  end if;
end $$;
alter table public.global_chat enable row level security;
create index if not exists global_chat_created_at_idx on public.global_chat (created_at desc);
