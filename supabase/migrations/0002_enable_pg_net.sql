-- Migration: Enable pg_net extension
-- Description: Enable pg_net extension to allow HTTP requests from PostgreSQL triggers

-- Enable pg_net extension (allows HTTP calls from PostgreSQL)
create extension if not exists pg_net;

comment on extension pg_net is 'Extension that enables HTTP requests from PostgreSQL, used for calling Edge Functions from triggers';

