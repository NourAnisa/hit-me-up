-- ============================================================================
-- Hit Me Up (Clean-Room Rebuild) - Initial Supabase PostgreSQL Schema
-- Compliant with Google Play Store & Apple App Store UGC / Account Deletion
-- ============================================================================

create extension if not exists "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. PROFILES (extends Supabase auth.users)
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    username text unique not null check (char_length(username) between 3 and 32),
    display_name text not null default '' check (char_length(display_name) <= 64),
    bio text not null default '' check (char_length(bio) <= 240),
    country_code char(2) not null default 'ID',
    avatar_url text,
    push_token text,
    notifications_enabled boolean not null default true,
    is_banned boolean not null default false,
    ban_reason text,
    last_seen_at timestamptz not null default now(),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index if not exists idx_profiles_country_last_seen
    on public.profiles (country_code, last_seen_at desc)
    where is_banned = false;

-- Auto-update updated_at
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
    before update on public.profiles
    for each row execute function public.set_updated_at();

-- Auto-create profile row when a new auth.users signs up
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
    base_username text;
begin
    base_username := coalesce(
        nullif(new.raw_user_meta_data ->> 'username', ''),
        'user_' || substr(replace(new.id::text, '-', ''), 1, 10)
    );
    insert into public.profiles (id, username, display_name)
    values (
        new.id,
        base_username,
        coalesce(new.raw_user_meta_data ->> 'display_name', base_username)
    )
    on conflict (id) do nothing;
    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.handle_new_user();

-- ----------------------------------------------------------------------------
-- 2. CONVERSATIONS (1-on-1 rooms, normalized user_a < user_b)
-- ----------------------------------------------------------------------------
create table if not exists public.conversations (
    id uuid primary key default gen_random_uuid(),
    user_a uuid not null references public.profiles(id) on delete cascade,
    user_b uuid not null references public.profiles(id) on delete cascade,
    last_message_at timestamptz not null default now(),
    created_at timestamptz not null default now(),
    constraint chk_distinct_users check (user_a <> user_b),
    constraint chk_ordered_pair check (user_a < user_b),
    constraint uq_conversation_pair unique (user_a, user_b)
);

create index if not exists idx_conversations_user_a on public.conversations (user_a, last_message_at desc);
create index if not exists idx_conversations_user_b on public.conversations (user_b, last_message_at desc);

-- ----------------------------------------------------------------------------
-- 3. MESSAGES (text, image, mini-game invite/result)
-- ----------------------------------------------------------------------------
create table if not exists public.messages (
    id uuid primary key default gen_random_uuid(),
    conversation_id uuid not null references public.conversations(id) on delete cascade,
    sender_id uuid not null references public.profiles(id) on delete cascade,
    message_type text not null default 'text'
        check (message_type in ('text', 'image', 'game_invite', 'game_result')),
    content text not null default '' check (char_length(content) <= 2000),
    image_url text,
    metadata jsonb not null default '{}'::jsonb,
    read_at timestamptz,
    created_at timestamptz not null default now()
);

create index if not exists idx_messages_conversation_created
    on public.messages (conversation_id, created_at desc);

-- ----------------------------------------------------------------------------
-- 4. BLOCKED USERS (Required by Play Store & Apple App Store UGC Guideline 1.2)
-- ----------------------------------------------------------------------------
create table if not exists public.blocked_users (
    blocker_id uuid not null references public.profiles(id) on delete cascade,
    blocked_id uuid not null references public.profiles(id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (blocker_id, blocked_id),
    constraint chk_no_self_block check (blocker_id <> blocked_id)
);

create index if not exists idx_blocked_users_blocked on public.blocked_users (blocked_id);

-- ----------------------------------------------------------------------------
-- 5. USER REPORTS (Required by Play Store & Apple App Store UGC Guideline 1.2)
-- ----------------------------------------------------------------------------
create table if not exists public.user_reports (
    id uuid primary key default gen_random_uuid(),
    reporter_id uuid not null references public.profiles(id) on delete cascade,
    reported_user_id uuid not null references public.profiles(id) on delete cascade,
    message_id uuid references public.messages(id) on delete set null,
    reason text not null check (reason in ('spam', 'harassment', 'inappropriate_image', 'scam', 'other')),
    details text not null default '' check (char_length(details) <= 1000),
    status text not null default 'open' check (status in ('open', 'reviewed', 'actioned', 'dismissed')),
    created_at timestamptz not null default now(),
    constraint chk_no_self_report check (reporter_id <> reported_user_id)
);

create index if not exists idx_user_reports_status on public.user_reports (status, created_at desc);

-- ----------------------------------------------------------------------------
-- 6. MINI-GAME SCORES (Catch Otter, Gun Strike, Find Me)
-- ----------------------------------------------------------------------------
create table if not exists public.game_scores (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.profiles(id) on delete cascade,
    conversation_id uuid references public.conversations(id) on delete set null,
    game_type text not null check (game_type in ('catch_otter', 'gun_strike', 'find_me')),
    score integer not null check (score >= 0 and score <= 1000000),
    duration_ms integer not null default 0 check (duration_ms >= 0),
    played_at timestamptz not null default now()
);

create index if not exists idx_game_scores_leaderboard
    on public.game_scores (game_type, score desc, played_at asc);
create index if not exists idx_game_scores_user
    on public.game_scores (user_id, game_type, played_at desc);

-- ----------------------------------------------------------------------------
-- 7. ROW LEVEL SECURITY (RLS)
-- ----------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.blocked_users enable row level security;
alter table public.user_reports enable row level security;
alter table public.game_scores enable row level security;

-- Profiles: authenticated users can read non-banned profiles; owner can update own profile
create policy "profiles_select_authenticated"
    on public.profiles for select
    to authenticated
    using (is_banned = false or id = auth.uid());

create policy "profiles_update_own"
    on public.profiles for update
    to authenticated
    using (id = auth.uid())
    with check (id = auth.uid());

-- Conversations: only participants can see or create
create policy "conversations_select_participant"
    on public.conversations for select
    to authenticated
    using (auth.uid() = user_a or auth.uid() = user_b);

create policy "conversations_insert_participant"
    on public.conversations for insert
    to authenticated
    with check (auth.uid() = user_a or auth.uid() = user_b);

-- Messages: only participants of the conversation can read/send
create policy "messages_select_participant"
    on public.messages for select
    to authenticated
    using (
        exists (
            select 1 from public.conversations c
            where c.id = messages.conversation_id
              and (c.user_a = auth.uid() or c.user_b = auth.uid())
        )
    );

create policy "messages_insert_participant"
    on public.messages for insert
    to authenticated
    with check (
        sender_id = auth.uid()
        and exists (
            select 1 from public.conversations c
            where c.id = messages.conversation_id
              and (c.user_a = auth.uid() or c.user_b = auth.uid())
        )
    );

-- Blocked users: only blocker can view/manage own blocks
create policy "blocked_users_manage_own"
    on public.blocked_users for all
    to authenticated
    using (blocker_id = auth.uid())
    with check (blocker_id = auth.uid());

-- Reports: reporter can insert and view own reports
create policy "user_reports_insert_own"
    on public.user_reports for insert
    to authenticated
    with check (reporter_id = auth.uid());

create policy "user_reports_select_own"
    on public.user_reports for select
    to authenticated
    using (reporter_id = auth.uid());

-- Game scores: anyone authenticated can read leaderboard; users insert own scores
create policy "game_scores_select_authenticated"
    on public.game_scores for select
    to authenticated
    using (true);

create policy "game_scores_insert_own"
    on public.game_scores for insert
    to authenticated
    with check (user_id = auth.uid());

-- ----------------------------------------------------------------------------
-- 8. STORAGE BUCKETS (Avatars & Chat Images - replaces AWS S3)
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
    ('avatars', 'avatars', true, 2097152, array['image/webp', 'image/jpeg', 'image/png']),
    ('chat-images', 'chat-images', false, 5242880, array['image/webp', 'image/jpeg', 'image/png'])
on conflict (id) do nothing;

create policy "avatars_public_read"
    on storage.objects for select
    using (bucket_id = 'avatars');

create policy "avatars_owner_write"
    on storage.objects for insert
    to authenticated
    with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "chat_images_authenticated_write"
    on storage.objects for insert
    to authenticated
    with check (bucket_id = 'chat-images' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "chat_images_authenticated_read"
    on storage.objects for select
    to authenticated
    using (bucket_id = 'chat-images');
