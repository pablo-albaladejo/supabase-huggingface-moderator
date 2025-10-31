-- Migration: Create moderation trigger
-- Description: Trigger function that calls the Edge Function when a new comment is inserted

-- Function that handles new comment insertions
-- It calls the moderator Edge Function via HTTP using pg_net
create or replace function public.handle_new_comment()
returns trigger
language plpgsql
security definer
as $$
declare
    function_url text;
    supabase_url text;
    service_role_key text;
begin
    -- Get Supabase URL from app settings (set via Supabase CLI or environment)
    begin
        supabase_url := current_setting('app.settings.supabase_url', true);
    exception when others then
        supabase_url := null;
    end;
    
    -- Build function URL (use localhost for local development, cloud URL for production)
    if supabase_url is not null and supabase_url != '' then
        function_url := supabase_url || '/functions/v1/moderator';
    else
        -- Default to local development URL
        function_url := 'http://127.0.0.1:54321/functions/v1/moderator';
    end if;
    
    -- Get service role key from app settings
    begin
        service_role_key := current_setting('app.settings.service_role_key', true);
    exception when others then
        service_role_key := null;
    end;
    
    -- Prepare headers for HTTP request
    declare
        headers jsonb := jsonb_build_object('Content-Type', 'application/json');
    begin
        -- Add Authorization header if service role key is available
        if service_role_key is not null and service_role_key != '' then
            headers := headers || jsonb_build_object('Authorization', format('Bearer %s', service_role_key));
        end if;
        
        -- Make async HTTP POST to Edge Function
        -- Note: pg_net.http_post is non-blocking, so the trigger returns immediately
        perform net.http_post(
            url := function_url,
            headers := headers,
            body := jsonb_build_object('record', row_to_json(NEW))
        );
    end;
    
    return NEW;
end;
$$;

-- Create trigger that fires after each INSERT on comments table
create trigger on_new_comment
    after insert on public.comments
    for each row
    execute procedure public.handle_new_comment();

comment on function public.handle_new_comment() is 'Trigger function that calls the moderator Edge Function when a new comment is inserted';
comment on trigger on_new_comment on public.comments is 'Automatically triggers moderation analysis for new comments';

