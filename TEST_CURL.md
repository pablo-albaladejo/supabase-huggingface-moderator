# Testing the Moderator Edge Function with cURL

This guide shows how to test the Moderator Edge Function directly using `curl`.

## Prerequisites

- Edge Function must be deployed
- You need your Supabase project URL
- You need either:
  - The `anon` key (for public access, if RLS is configured)
  - The `service_role` key (for direct testing)

## Test Command

### Basic Test (Safe Content)

```bash
curl --location 'https://[YOUR-PROJECT-REF].supabase.co/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "This is a test comment to moderate",
      "moderation_status": "pending"
    }
  }'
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
3. **High score** (≥ threshold, default 0.8) → `rejected`
4. **Low score** (< threshold) → `approved`

## Error Responses

### Missing Required Fields

```json
{
  "error": "Missing required fields in record"
}
```

### Missing Environment Variables

```json
{
  "error": "Missing required environment variables"
}
```

### Internal Server Error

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

Here's a complete working example (replace `[YOUR-PROJECT-REF]` with your actual project reference):

```bash
curl --location 'https://[YOUR-PROJECT-REF].supabase.co/functions/v1/moderator' \
  --header 'Content-Type: application/json' \
  --data '{
    "record": {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "original_text": "This is a test comment to moderate",
      "moderation_status": "pending"
    }
  }'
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

