-- ============================================================================
-- Migration 0004: Otter Coins, Daily Check-In & Voice Notes
-- ============================================================================

alter table public.profiles
    add column if not exists otter_coins integer not null default 50 check (otter_coins >= 0),
    add column if not exists last_checkin_date date;

-- Allow 'voice' message_type in messages
alter table public.messages drop constraint if exists messages_message_type_check;
alter table public.messages
    add constraint messages_message_type_check
    check (message_type in ('text', 'image', 'voice', 'game_invite', 'game_result'));

-- Dedicated bucket for Voice Notes
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
    ('voice-notes', 'voice-notes', true, 5242880, array['audio/mpeg', 'audio/mp4', 'audio/m4a', 'audio/webm', 'audio/ogg', 'audio/wav', 'audio/aac'])
on conflict (id) do nothing;

do $$
begin
    if not exists (
        select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'voice_notes_public_read'
    ) then
        create policy "voice_notes_public_read"
            on storage.objects for select
            using (bucket_id = 'voice-notes');
    end if;
    if not exists (
        select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'voice_notes_auth_write'
    ) then
        create policy "voice_notes_auth_write"
            on storage.objects for insert
            to authenticated
            with check (bucket_id = 'voice-notes' and (storage.foldername(name))[1] = auth.uid()::text);
    end if;
end $$;
