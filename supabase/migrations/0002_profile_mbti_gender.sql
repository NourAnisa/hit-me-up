-- ============================================================================
-- Migration 0002: Gender, MBTI, Hey! Popularity Counter & Profile Boost
-- ============================================================================

alter table public.profiles
    add column if not exists gender text not null default 'unspecified'
        check (gender in ('male', 'female', 'other', 'unspecified')),
    add column if not exists mbti text not null default ''
        check (char_length(mbti) <= 4),
    add column if not exists hey_count integer not null default 0
        check (hey_count >= 0),
    add column if not exists boosted_until timestamptz;

create index if not exists idx_profiles_boost_last_seen
    on public.profiles (boosted_until desc nulls last, last_seen_at desc)
    where is_banned = false;
