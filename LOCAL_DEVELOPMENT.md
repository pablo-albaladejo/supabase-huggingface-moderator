# Local Development Guide

This guide explains how to develop and test the Moderator Edge Function locally without deploying to production.

## Quick Start

### Option 1: Using the Script (Recommended)

```bash
# 1. Make script executable (first time only)
chmod +x serve_local.sh

# 2. Run the script (it handles everything automatically)
./serve_local.sh

# 3. Test it (in another terminal)
curl --location 'http://localhost:54321/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "Test comment",
      "moderation_status": "pending"
    }
  }'
```

The script automatically:

- ✅ Checks if Supabase is running (starts it if needed)
- ✅ Loads environment variables from `.env.local` or `.env`
- ✅ Gets the local service_role key from `supabase status`
- ✅ Starts the Edge Function with all variables configured

### Option 2: Manual Setup

```bash
# 1. Start local Supabase
supabase start

# 2. Get your local service role key
supabase status

# 3. Set environment variables
export HF_API_KEY=your_huggingface_api_key
export SUPABASE_URL=http://127.0.0.1:54321
export SERVICE_ROLE_KEY=your_local_service_role_key

# 4. Serve the function locally
supabase functions serve moderator --no-verify-jwt --env-file .env.local

# 5. Test it (in another terminal)
curl --location 'http://localhost:54321/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "Test comment",
      "moderation_status": "pending"
    }
  }'
```

## Detailed Steps

### 1. Start Local Supabase

```bash
supabase start
```

This command:

- Starts PostgreSQL database
- Starts Edge Functions runtime
- Applies all migrations
- Starts Supabase Studio (dashboard)

Output will show:

```
API URL: http://127.0.0.1:54321
GraphQL URL: http://127.0.0.1:54321/graphql/v1
DB URL: postgresql://postgres:postgres@127.0.0.1:54322/postgres
Studio URL: http://127.0.0.1:54323
anon key: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
service_role key: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

### 2. Get Local Credentials

```bash
supabase status
```

Copy the `service_role key` from the output. You'll need it for the `SERVICE_ROLE_KEY` environment variable.

### 3. Configure Environment Variables

You have several options:

#### Option A: Export in Terminal Session

```bash
export HF_API_KEY=your_huggingface_api_key_here
export SUPABASE_URL=http://127.0.0.1:54321
export SERVICE_ROLE_KEY=your_local_service_role_key_from_status
export HF_MODEL=KoalaAI/Text-Moderation  # Optional
export MODERATION_THRESHOLD=0.1  # Optional
```

#### Option B: Create `.env.local` File

Create `.env.local` in the project root:

```bash
HF_API_KEY=your_huggingface_api_key_here
SUPABASE_URL=http://127.0.0.1:54321
SERVICE_ROLE_KEY=your_local_service_role_key_from_status
HF_MODEL=KoalaAI/Text-Moderation
MODERATION_THRESHOLD=0.1
```

Note: `.env.local` is typically gitignored, so it won't be committed.

#### Option C: Use Supabase Secrets (Local)

```bash
supabase secrets set HF_API_KEY=your_huggingface_api_key
supabase secrets set SERVICE_ROLE_KEY=your_local_service_role_key
```

### 4. Serve the Function Locally

```bash
supabase functions serve moderator --no-verify-jwt
```

Options:

- `--no-verify-jwt`: Disable JWT verification (needed for internal triggers)
- `--env-file .env.local`: Load environment variables from file

The function will be available at:

- `http://localhost:54321/functions/v1/moderator`

**Hot Reload**: The `serve` command watches for file changes and automatically reloads the function when you edit the code.

### 5. Test the Function

#### Using cURL

```bash
curl --location 'http://localhost:54321/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "This is a test comment",
      "moderation_status": "pending"
    }
  }'
```

#### Using the Database Trigger

1. Open Supabase Studio: `http://localhost:54323`
2. Go to **Table Editor** → **comments**
3. Insert a new row:
   ```sql
   INSERT INTO public.comments (original_text)
   VALUES ('This is a test comment');
   ```
4. The trigger will automatically call the Edge Function
5. Watch the `moderation_status` update in the table

### 6. View Logs

Logs are displayed in the terminal where you ran `supabase functions serve`:

```
[200] POST /functions/v1/moderator
  Headers: { "content-type": "application/json" }
  Body: { "record": { ... } }
```

## Development Workflow

1. **Make Code Changes**

   ```bash
   # Edit supabase/functions/moderator/index.ts
   # or supabase/functions/moderator/logic.ts
   ```

2. **Automatic Reload (Hot Reloading)**

- ✅ **The function automatically reloads when you save files**
- ✅ **No need to restart the server**
- ✅ Just edit `supabase/functions/moderator/index.ts` or `logic.ts` and save
- ✅ Changes are reflected immediately on the next request

**How it works:**

- `supabase functions serve` watches for file changes
- When you save a file, it automatically reloads the function
- Next request uses the updated code

3. **Test Changes**

```bash
# Run your test curl command again
# Or insert a new comment in the database
```

4. **Debugging with Logs**

The function includes detailed logging:

- `[Request]` - Request received and parsed
- `[HF]` - Hugging Face API calls and responses
- `[Moderation]` - Moderation decision logic
- `[Database]` - Database update operations
- `[Success]` - Successful completion
- `[Error]` - Error details

**View logs:**

- Logs appear in the terminal where you ran `serve_local.sh` or `supabase functions serve`
- All `console.log()` and `console.error()` output appears there
- Logs include full HF API responses for debugging

**Example log output:**

```
[Request] Received moderation request at 2025-10-31T18:00:00.000Z
[Request] Comment ID: 550e8400-e29b-41d4-a716-446655440000
[Request] Text length: 25 characters
[HF] Analyzing text with model: KoalaAI/Text-Moderation
[HF] Input text: "This is a test comment"
[HF] Result received: {
  "label": "OK",
  "score": 0.9906999468803406
}
[HF] Raw output: [...]
[Moderation] Threshold: 0.1
[Moderation] Decision: rejected (label: "OK", score: 0.9906999468803406)
[Database] Updating comment 550e8400-e29b-41d4-a716-446655440000 with status: rejected
[Success] Comment 550e8400-e29b-41d4-a716-446655440000 moderated successfully as: rejected
```

## Environment Variables Reference

| Variable               | Required | Description             | Local Value                         |
| ---------------------- | -------- | ----------------------- | ----------------------------------- |
| `HF_API_KEY`           | Yes      | Hugging Face API key    | Your HF token                       |
| `SUPABASE_URL`         | Yes      | Supabase API URL        | `http://127.0.0.1:54321`            |
| `SERVICE_ROLE_KEY`     | Yes      | Service role key        | From `supabase status`              |
| `HF_MODEL`             | No       | Hugging Face model name | `KoalaAI/Text-Moderation` (default) |
| `MODERATION_THRESHOLD` | No       | Moderation threshold    | `0.1` (default)                     |

## Troubleshooting

### Function Not Starting

**Error**: `Failed to start function`

- Check that Supabase is running: `supabase status`
- Verify environment variables are set: `echo $HF_API_KEY`
- Check function syntax: `deno check supabase/functions/moderator/index.ts`

### Missing Environment Variables

**Error**: `Missing required environment variables`

- Export variables in your terminal session, or
- Use `--env-file .env.local` flag, or
- Set secrets: `supabase secrets set VARIABLE_NAME=value`

### Cannot Connect to Database

**Error**: `Failed to update database`

- Ensure local Supabase is running: `supabase start`
- Verify `SERVICE_ROLE_KEY` is correct (from `supabase status`)
- Check `SUPABASE_URL` is `http://127.0.0.1:54321`

### Function Returns 404

- Verify function name: `supabase functions serve moderator`
- Check URL: `http://localhost:54321/functions/v1/moderator`
- Ensure Supabase is running: `supabase status`

## Differences: Local vs Production

| Feature          | Local                        | Production                          |
| ---------------- | ---------------------------- | ----------------------------------- |
| URL              | `http://localhost:54321`     | `https://[PROJECT-REF].supabase.co` |
| Database         | Local PostgreSQL             | Cloud PostgreSQL                    |
| Secrets          | Environment variables        | `supabase secrets set`              |
| Hot Reload       | ✅ Yes                       | ❌ No                               |
| Logs             | Terminal output              | `supabase functions logs`           |
| JWT Verification | Optional (`--no-verify-jwt`) | Configurable                        |

## Next Steps

- ✅ Function working locally?
- Deploy to production: `./deploy.sh`
- Or continue development with hot reload
- Run unit tests: `deno test tests/`

## Useful Commands

```bash
# Start/stop Supabase
supabase start
supabase stop

# View status and credentials
supabase status

# Serve function with environment file
supabase functions serve moderator --no-verify-jwt --env-file .env.local

# Check function syntax
deno check supabase/functions/moderator/index.ts

# View database migrations
supabase migration list

# Reset local database
supabase db reset
```
