create table if not exists profiles (
  user_id text primary key,
  nickname text not null unique check (char_length(nickname) between 3 and 20),
  accepted_at timestamptz not null default now()
);
create table if not exists saves (
  user_id text primary key,
  data jsonb not null check (octet_length(data::text) < 200000),
  updated_at timestamptz not null default now()
);
create table if not exists posts (
  id uuid primary key default gen_random_uuid(),
  user_id text not null,
  nickname text not null,
  kind text not null check (kind in ('dica','experiencia','meme')),
  body text not null default '' check (char_length(body) <= 600),
  image_path text,
  hidden boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references posts(id) on delete cascade,
  user_id text not null,
  nickname text not null,
  body text not null check (char_length(body) between 1 and 300),
  hidden boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists reports (
  reporter text not null,
  target_id uuid not null,
  target_kind text not null check (target_kind in ('post','comment')),
  reason text not null default '',
  created_at timestamptz not null default now(),
  primary key (reporter, target_id)
);
create table if not exists blocks (
  user_id text not null default user_id(),
  blocked_id text not null,
  created_at timestamptz not null default now(),
  primary key (user_id, blocked_id)
);
alter table profiles enable row level security;
alter table saves enable row level security;
alter table posts enable row level security;
alter table comments enable row level security;
alter table reports enable row level security;
alter table blocks enable row level security;
-- Escrita de perfil, publicação, comentário e denúncia só pela função (com moderação).
create policy "read profiles" on profiles for select using (user_id() is not null);
create policy "own save" on saves for all using (user_id = user_id()) with check (user_id = user_id());
create policy "read posts" on posts for select using (user_id() is not null and not hidden
  and not exists (select 1 from blocks b where b.user_id = user_id() and b.blocked_id = posts.user_id));
create policy "read comments" on comments for select using (user_id() is not null and not hidden
  and not exists (select 1 from blocks b where b.user_id = user_id() and b.blocked_id = comments.user_id));
create policy "own blocks" on blocks for all using (user_id = user_id()) with check (user_id = user_id());
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('memes','memes',true,2097152,array['image/jpeg']) on conflict (id) do nothing;
