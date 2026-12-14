-- ============================================================================
-- Migration 0003: Omi-style Features (VIP, Who Sent Hey!, Daily Quiz, Boost)
-- ============================================================================

alter table public.profiles
    add column if not exists is_vip boolean not null default false,
    add column if not exists love_style text not null default '' check (char_length(love_style) <= 32);

-- Track who sent "Hey!" / Like to whom (powers Omi "See Who Likes You")
create table if not exists public.hey_likes (
    sender_id uuid not null references public.profiles(id) on delete cascade,
    receiver_id uuid not null references public.profiles(id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (sender_id, receiver_id),
    constraint chk_no_self_hey check (sender_id <> receiver_id)
);

create index if not exists idx_hey_likes_receiver
    on public.hey_likes (receiver_id, created_at desc);

-- Daily Compatibility Quiz answers (powers Omi Dating Quiz & Love Style)
create table if not exists public.daily_quiz_answers (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.profiles(id) on delete cascade,
    quiz_date date not null default current_date,
    question_id text not null,
    answer_index smallint not null check (answer_index between 0 and 3),
    created_at timestamptz not null default now(),
    constraint uq_user_quiz_q unique (user_id, quiz_date, question_id)
);

alter table public.hey_likes enable row level security;
alter table public.daily_quiz_answers enable row level security;

create policy "hey_likes_select_own"
    on public.hey_likes for select
    to authenticated
    using (sender_id = auth.uid() or receiver_id = auth.uid());

create policy "hey_likes_insert_own"
    on public.hey_likes for insert
    to authenticated
    with check (sender_id = auth.uid());

create policy "quiz_manage_own"
    on public.daily_quiz_answers for all
    to authenticated
    using (user_id = auth.uid())
    with check (user_id = auth.uid());
