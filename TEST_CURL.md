# Testing the Moderator Edge Function with cURL

This guide shows how to test the Moderator Edge Function directly using `curl`, both locally and in production.

## Prerequisites

### For Local Testing

- Supabase CLI installed and configured
- Local Supabase instance running (`supabase start`)
- Environment variables configured (see below)

### For Production Testing

- Edge Function must be deployed
- You need your Supabase project URL
- You need either:
  - The `anon` key (for public access, if RLS is configured)
  - The `service_role` key (for direct testing)

## Local Testing

### 1. Start Local Supabase

```bash
supabase start
```

This will start all local services including the Edge Functions runtime.

### 2. Configure Environment Variables

Set the required environment variables for local development:

```bash
# Option 1: Export in your terminal
export HF_API_KEY=your_huggingface_api_key
export SUPABASE_URL=http://127.0.0.1:54321
export SERVICE_ROLE_KEY=your_local_service_role_key

# Option 2: Create a .env.local file (loaded automatically)
# HF_API_KEY=your_huggingface_api_key
# SUPABASE_URL=http://127.0.0.1:54321
# SERVICE_ROLE_KEY=your_local_service_role_key
```

To get your local service role key:

```bash
supabase status
# Look for "service_role key" in the output
```

### 3. Start the Function Locally

```bash
supabase functions serve moderator --no-verify-jwt
```

The function will be available at: `http://localhost:54321/functions/v1/moderator`

### 4. Test with cURL

```bash
curl --location 'http://localhost:54321/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "This is a test comment to moderate",
      "moderation_status": "pending"
    }
  }'
```

### 5. Hot Reload (Development Mode)

The `serve` command watches for file changes and automatically reloads:

```bash
# Edit supabase/functions/moderator/index.ts
# The function will automatically reload
```

## Production Testing

## Test Command

### Basic Test (Safe Content)

**Important**: The comment ID must exist in the database first!

Option 1: Insert a comment first, then test with its real ID:

```sql
-- Insert a comment in Supabase Studio or via SQL
INSERT INTO public.comments (original_text)
VALUES ('This is a test comment to moderate')
RETURNING id;
-- Copy the returned UUID and use it in the curl below
```

```bash
curl --location 'https://[YOUR-PROJECT-REF].supabase.co/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "[USE-REAL-UUID-FROM-DATABASE]",
      "original_text": "This is a test comment to moderate",
      "moderation_status": "pending"
    }
  }'
```

Option 2: Let the trigger handle it (recommended for testing):

```sql
-- Just insert a comment and the trigger will automatically call the function
INSERT INTO public.comments (original_text)
VALUES ('This is a test comment to moderate');
-- Watch the moderation_status change automatically!
```

**Note**: If the function is deployed with `--no-verify-jwt`, you don't need the Authorization header for testing.

### Expected Response (Approved)

```json
{
  "success": true,
  "comment_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "approved",
  "ai_result": {
    "label": "OK",
    "score": 0.123456789
  }
}
```

### Test with Toxic Content

```bash
curl --location 'https://[YOUR-PROJECT-REF].supabase.co/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --header 'Authorization: Bearer [YOUR-ANON-KEY]' \
  --data '{
    "record": {
      "id": "660e8400-e29b-41d4-a716-446655440001",
      "original_text": "This is toxic content that should be rejected",
      "moderation_status": "pending"
    }
  }'
```

### Expected Response (Rejected)

Example response with rejected content:

```json
{
  "success": true,
  "comment_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "rejected",
  "ai_result": {
    "label": "OK",
    "score": 0.9914299845695496
  }
}
```

**Note**: The model may return `"label": "OK"` even for content with a high toxicity score. The moderation logic evaluates both the label and the score to determine the final status. In this case, the high score (≥ threshold) results in `"status": "rejected"`.

## Response Fields

- `success`: Boolean indicating if the operation completed
- `comment_id`: UUID of the comment that was moderated
- `status`: Final moderation status (`approved` or `rejected`)
- `ai_result`: Object containing:
  - `label`: Classification label from the AI model
  - `score`: Confidence score (0.0 to 1.0)

## Status Determination Logic

The moderation status is determined by:

1. **Toxic labels** (toxic, toxicity, hate, abuse, harmful) with score ≥ threshold → `rejected`
2. **Safe labels** (safe, non-toxic, acceptable, clean) → `approved`
3. **High score** (≥ threshold, default 0.1) → `rejected`
4. **Low score** (< threshold) → `approved`

## Error Responses

### 404 Comment Not Found

If you try to moderate a comment that doesn't exist:

```json
{
  "error": "Comment not found",
  "message": "Comment with ID 550e8400-e29b-41d4-a716-446655440000 does not exist in the database.",
  "comment_id": "550e8400-e29b-41d4-a716-446655440000"
}
```

**Solution**: Insert the comment first, then call the function with its real ID.

### 400 Missing Required Fields

```json
{
  "error": "Missing required fields in record"
}
```

### 500 Missing Environment Variables

```json
{
  "error": "Missing required environment variables"
}
```

### 500 Internal Server Error

```json
{
  "error": "Internal server error",
  "details": "Error message here"
}
```

## Using Service Role Key (Direct Testing)

If testing directly without authentication middleware:

```bash
# Get your service role key from Supabase Dashboard → Settings → API
curl --location 'https://[YOUR-PROJECT-REF].supabase.co/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --header 'Authorization: Bearer [YOUR-SERVICE-ROLE-KEY]' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "This is a test comment",
      "moderation_status": "pending"
    }
  }'
```

## Testing Without Authentication

If your Edge Function is deployed with `--no-verify-jwt` (which is the case for internal triggers), you can test without the Authorization header:

```bash
curl --location 'https://[YOUR-PROJECT-REF].supabase.co/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "This is a test comment",
      "moderation_status": "pending"
    }
  }'
```

## Integration with Database Triggers

When a comment is inserted into the database via the trigger, the Edge Function is called automatically. The trigger sends the same payload format:

```sql
-- The trigger automatically calls the function with:
{
  "record": {
    "id": "<uuid>",
    "original_text": "<text>",
    "moderation_status": "pending",
    "created_at": "<timestamp>"
  }
}
```

## Troubleshooting

### 404 Not Found

- Verify the function is deployed: `supabase functions list`
- Check the project ref in the URL matches your project

### 401 Unauthorized

- If using `--verify-jwt`, ensure you include a valid `Authorization: Bearer <token>` header
- Or redeploy with `--no-verify-jwt` for internal-only access

### 500 Internal Server Error

- Check function logs: `supabase functions logs moderator --follow`
- Verify secrets are set: `supabase secrets list`
- Ensure `HF_API_KEY` and `SERVICE_ROLE_KEY` are configured

### Timeout

- Hugging Face model may be loading (cold start). Wait and retry.
- Check Hugging Face API status

## Working Example

**⚠️ Important**: The comment ID must exist in the database! The function will update an existing row, not create a new one.

**Step 1**: Insert a comment first (in Supabase Studio or via SQL):

```sql
INSERT INTO public.comments (original_text)
VALUES ('This is a test comment to moderate')
RETURNING id;
```

**Step 2**: Use the returned UUID in your curl command:

```bash
curl --location 'https://[YOUR-PROJECT-REF].supabase.co/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "[REPLACE-WITH-ACTUAL-UUID]",
      "original_text": "This is a test comment to moderate",
      "moderation_status": "pending"
    }
  }'
```

**Better approach**: Just insert a comment and let the trigger handle it automatically:

```sql
INSERT INTO public.comments (original_text)
VALUES ('This is a test comment to moderate');
-- The trigger will automatically call the function and update the status
```

Response:

```json
{
  "success": true,
  "comment_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "rejected",
  "ai_result": {
    "label": "OK",
    "score": 0.9914299845695496
  }
}
```

## Quick Test Script

### Option 1: Insert and let trigger handle it (Easiest)

Create a file `test_insert.sql`:

```sql
-- Insert a comment - trigger will automatically call the function
INSERT INTO public.comments (original_text)
VALUES ('This is a test comment');

-- Check the result
SELECT id, original_text, moderation_status, ai_result
FROM public.comments
ORDER BY created_at DESC
LIMIT 1;
```

Run it in Supabase Studio SQL Editor or via CLI:

```bash
psql [connection-string] -f test_insert.sql
```

### Option 2: Insert first, then use curl

**Step 1**: Insert a comment and get its ID:

```sql
INSERT INTO public.comments (original_text)
VALUES ('This is a test comment')
RETURNING id;
-- Copy the UUID returned
```

**Step 2**: Use that UUID in curl (replace `[REAL-UUID]` with the UUID from step 1):

```bash
curl --location 'http://localhost:54321/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "[REAL-UUID]",
      "original_text": "This is a test comment",
      "moderation_status": "pending"
    }
  }'
```

## Example Script

Save this as `test_function.sh`:

```bash
#!/bin/bash

PROJECT_REF="[YOUR-PROJECT-REF]"
COMMENT_ID="550e8400-e29b-41d4-a716-446655440000"
COMMENT_TEXT="${1:-This is a test comment to moderate}"

curl --location "https://${PROJECT_REF}.supabase.co/functions/v1/moderator" \
  --header 'Content-Type: application/json' \
  --data "{
    \"record\": {
      \"id\": \"${COMMENT_ID}\",
      \"original_text\": \"${COMMENT_TEXT}\",
      \"moderation_status\": \"pending\"
    }
  }" | jq
```

Make it executable and run:

```bash
chmod +x test_function.sh
./test_function.sh "Your comment text here"
```
