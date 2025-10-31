-- Migration: Create comments table
-- Description: Initial schema for storing comments with moderation status

create table if not exists public.comments (
    id uuid default gen_random_uuid() primary key,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    original_text text not null,
    moderation_status text default 'pending' not null,
    ai_result jsonb
);

-- Add index on moderation_status for faster queries
create index if not exists idx_comments_moderation_status 
    on public.comments(moderation_status);

-- Add index on created_at for sorting
create index if not exists idx_comments_created_at 
    on public.comments(created_at desc);

comment on table public.comments is 'Table storing comments and their moderation status';
comment on column public.comments.moderation_status is 'Status: pending, approved, or rejected';

