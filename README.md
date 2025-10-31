# Supabase + Hugging Face Text Moderator

Serverless and event-driven text moderation service built 100% on Supabase, using Hugging Face Inference API for content analysis.

## 🏗️ Architecture

This project implements a fully serverless architecture within the Supabase ecosystem:

```
┌─────────────┐
│   Client    │
│  (Inserts   │
│  comment)   │
└──────┬──────┘
       │
       ▼
┌─────────────────┐
│  Supabase DB    │
│  (comments)     │
└──────┬──────────┘
       │
       │ Trigger (AFTER INSERT)
       ▼
┌─────────────────┐
│  pg_net (HTTP)  │
│  (Call to       │
│   Edge Function)│
└──────┬──────────┘
       │
       ▼
┌─────────────────┐      ┌──────────────────┐
│  Edge Function  │─────▶│  Hugging Face    │
│  (TypeScript)   │      │  Inference API   │
│                 │◀─────│  (toxic-bert)    │
└──────┬──────────┘      └──────────────────┘
       │
       │ Updates comment
       ▼
┌─────────────────┐
│  Supabase DB    │
│  (Status:       │
│   approved/     │
│   rejected)     │
└─────────────────┘
```

### Components

1. **Database**: `comments` table in PostgreSQL (Supabase)
2. **Trigger**: `handle_new_comment()` that executes automatically after each INSERT
3. **Edge Function**: TypeScript function that:
   - Receives the trigger payload
   - Calls Hugging Face API
   - Decides status (approved/rejected)
   - Updates the database
4. **AI**: Hugging Face Inference API with `toxic-bert` model

## 📋 Prerequisites

- **Supabase CLI**: Installed and configured

  ```bash
  # macOS (Homebrew)
  brew install supabase/tap/supabase

  # Other platforms: https://github.com/supabase/cli#install-the-cli
  ```

- **Supabase Account**: Project created at [app.supabase.com](https://app.supabase.com)
- **Hugging Face Token**: API Key from [huggingface.co/settings/tokens](https://huggingface.co/settings/tokens)
- **Deno 1.30+**: For local development (Edge Functions use Deno runtime)

## 🚀 Local Setup

### 1. Clone and Initialize

```bash
# If project is not yet initialized
supabase init

# Or clone this repository
git clone <repo-url>
cd supabase-huggingface-moderator
```

### 2. Configure Environment Variables

```bash
# Copy example file
cp .env.example .env

# Edit .env and fill in variables:
# - SUPABASE_PROJECT_REF: Project ID (e.g., xyzabcdefghijklmn)
# - SUPABASE_URL: Project URL (e.g., https://[YOUR-PROJECT-REF].supabase.co)
# - SERVICE_ROLE_KEY: Supabase Service Role Key (from Dashboard → Settings → API)
# - HF_API_KEY: Hugging Face API Key
# - (Optional) HF_MODEL: Hugging Face model name (default: KoalaAI/Text-Moderation)
# - (Optional) MODERATION_THRESHOLD: Moderation threshold (default: 0.1)
```

> 📝 **Quick Setup**: See [SETUP.md](./SETUP.md) for a detailed setup guide with your project-specific configuration.
>
> ⚠️ **Important**: The `SERVICE_ROLE_KEY` is the **service_role** key (not the anon key). Find it in Dashboard → Project Settings → API. **Note**: Cannot use `SUPABASE_SERVICE_KEY` because Supabase reserves the `SUPABASE_` prefix for environment variables.

### 3. Start Supabase Locally

```bash
# Start local services (PostgreSQL, Edge Functions, etc.)
supabase start
```

This command will start all necessary services and display access URLs.

### 4. Apply Local Migrations

```bash
# Migrations are applied automatically on start, but you can verify:
supabase db reset  # Resets DB and applies all migrations

# Or apply migrations without resetting:
supabase db push
```

**Note**: After migrations are applied, the `comments` table will be empty - this is normal! Insert test data to see the moderation in action.

### 5. Test Locally

#### Option A: Test via Database Trigger (Full Integration)

1. Start local Supabase (if not already running):

   ```bash
   supabase start
   ```

2. Access local Dashboard: `http://localhost:54323`
3. Go to **Table Editor** → **comments**
4. Insert a new record:
   ```sql
   INSERT INTO public.comments (original_text)
   VALUES ('This is a test comment');
   ```
5. Watch how the status automatically changes from `pending` to `approved` or `rejected`

#### Option B: Test Edge Function Directly (Development)

**Quick Start (Recommended):**

```bash
# Make script executable (first time only)
chmod +x serve_local.sh

# Run the function locally (automatically loads .env.local or .env)
./serve_local.sh
```

The script automatically:

- ✅ Checks if Supabase is running (starts it if needed)
- ✅ Loads environment variables from `.env.local` or `.env`
- ✅ Gets local service_role key automatically from `supabase status`
- ✅ Verifies all required variables are set
- ✅ Starts the Edge Function with all variables configured

**Manual Setup (Alternative):**

1. Set local environment variables (create `.env.local` or export them):

   ```bash
   export HF_API_KEY=your_huggingface_api_key
   export SUPABASE_URL=http://127.0.0.1:54321
   export SERVICE_ROLE_KEY=your_local_service_role_key
   ```

   To get the local service role key:

   ```bash
   supabase status
   # Look for "Secret key" in the output
   ```

2. Start the Edge Function locally:

   ```bash
   supabase functions serve moderator --no-verify-jwt --env-file .env.local
   ```

3. Test with curl:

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

   The function will run at: `http://localhost:54321/functions/v1/moderator`

## 🚢 Production Deployment

Deployment is fully automated via the `deploy.sh` script:

```bash
# Make script executable (only first time)
chmod +x deploy.sh

# Run deployment
./deploy.sh
```

The script automatically:

1. ✅ Verifies environment variables
2. ✅ Links Supabase project
3. ✅ Configures secrets (API keys)
4. ✅ Applies database migrations (creates table, trigger, etc.)
5. ✅ Deploys Edge Function

**Important**: After migrations, the `comments` table will be empty. This is normal! The migrations create the table structure, but you need to insert data to test the moderation system.

### Configured Secrets

The following secrets are configured in the Edge Function:

- `HF_API_KEY`: Hugging Face API Key
- `SERVICE_ROLE_KEY`: Service Role Key (to update DB) - **Note**: Cannot use `SUPABASE_SERVICE_KEY` (SUPABASE\_ prefix is reserved)
- `SUPABASE_URL`: Automatically available (no need to set manually)
- `HF_MODEL`: (Optional) Hugging Face model name (default: `KoalaAI/Text-Moderation`)
- `MODERATION_THRESHOLD`: (Optional) Moderation threshold (default: 0.1)

**Important**: Supabase reserves the `SUPABASE_` prefix for environment variables, so we use `SERVICE_ROLE_KEY` instead of `SUPABASE_SERVICE_KEY`.

### Manual Secret Configuration

If you prefer to configure secrets manually:

```bash
supabase secrets set HF_API_KEY=your_api_key_here
supabase secrets set SERVICE_ROLE_KEY=your_service_role_key_here
# SUPABASE_URL is automatically available, no need to set it
```

## 🧪 Testing

### Unit Tests

Run unit tests for moderation logic:

```bash
# Run tests with Deno
deno test tests/
```

Tests are in `tests/test_logic.ts` and cover:

- Toxic content with high score → rejected
- Safe content with low score → approved
- Edge cases (thresholds, missing labels, etc.)
- Data type validation

### Manual Testing with cURL

Test the Edge Function directly using `curl`. See [TEST_CURL.md](./TEST_CURL.md) for detailed examples and testing scenarios.

**Local Testing:**

```bash
# Start function locally
supabase functions serve moderator --no-verify-jwt

# Test locally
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

**Production Testing:**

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

> 📚 **For detailed local development instructions, see [LOCAL_DEVELOPMENT.md](./LOCAL_DEVELOPMENT.md)**

## 📁 Project Structure

```
.
├── supabase/
│   ├── migrations/
│   │   ├── 0001_create_comments_table.sql      # Initial schema
│   │   ├── 0002_enable_pg_net.sql              # pg_net extension
│   │   └── 0003_create_moderation_trigger.sql  # Trigger that calls function
│   └── functions/
│       └── moderator/
│           ├── index.ts          # Main Edge Function handler
│           └── logic.ts          # Pure business logic (testable)
├── tests/
│   └── test_logic.ts            # Unit tests
├── .env.example                 # Environment variables template
├── deploy.sh                    # Automated deployment script
├── serve_local.sh               # Local development server script
├── SETUP.md                     # Detailed setup guide
├── LOCAL_DEVELOPMENT.md         # Local development guide
├── TEST_CURL.md                 # cURL testing examples
└── README.md                    # This documentation
```

## 🔧 Design Principles

### 1. Infrastructure as Code (IaC)

Everything is versioned in the repository:

- SQL migrations for schema and triggers
- Edge Function code
- Configuration via environment variables

**Nothing is configured via UI clicks.**

### 2. Separation of Concerns

- `index.ts`: Orchestration (receives request, coordinates, calls external APIs)
- `logic.ts`: Pure business logic (100% testable, no dependencies)

**Note**: The code is intentionally simplified. External API interactions (Hugging Face, Supabase) are handled directly in `index.ts` for simplicity.

### 3. Secret Management

- Secrets never hardcoded
- Loaded from `Deno.env.get()`
- Configured via `supabase secrets set`

### 4. Asynchrony

- Uses native `fetch` API for HTTP calls (Deno runtime)
- `async/await` throughout Edge Function
- Non-blocking operations

### 5. Testability

- Pure logic (`logic.ts`) with complete unit tests
- Edge Function (`index.ts`) testable via HTTP mocking

## 📊 Database Schema

### `comments` Table

```sql
create table public.comments (
    id uuid default gen_random_uuid() primary key,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    original_text text not null,
    moderation_status text default 'pending' not null,
    ai_result jsonb
);
```

**Fields:**

- `id`: Unique UUID
- `created_at`: Creation timestamp
- `original_text`: Text to moderate
- `moderation_status`: `'pending'`, `'approved'`, or `'rejected'`
- `ai_result`: JSON with complete Hugging Face result

## 🎯 How It Works

1. **Client inserts comment**: A row is inserted into `comments` with `moderation_status = 'pending'`
2. **Trigger fires**: The `on_new_comment` trigger executes automatically
3. **HTTP call to Edge Function**: `pg_net` makes a POST to the Edge Function with the new record
4. **AI analysis**: Edge Function calls Hugging Face API
5. **Moderation decision**: Pure logic decides `approved` or `rejected` based on result
6. **DB update**: Comment is updated with new status and AI result

All of this happens **automatically and asynchronously** without manual intervention.

## 🔍 Monitoring and Debugging

### View Edge Function Logs

```bash
# Real-time logs
supabase functions logs moderator --follow
```

### Check Status in Database

```sql
-- View pending comments
SELECT * FROM public.comments
WHERE moderation_status = 'pending';

-- View rejected comments
SELECT * FROM public.comments
WHERE moderation_status = 'rejected';

-- View AI result for a comment
SELECT id, original_text, moderation_status, ai_result
FROM public.comments
WHERE id = 'your-uuid-here';
```

## 🛠️ Troubleshooting

### Error: "HF_API_KEY not configured"

- Verify you ran `supabase secrets set HF_API_KEY=...`
- Or ensure it's in your `.env` and the `deploy.sh` script loads it

### Error: "Trigger doesn't execute"

- Verify `pg_net` extension is enabled: `SELECT * FROM pg_extension WHERE extname = 'pg_net';`
- Verify trigger exists: `SELECT * FROM pg_trigger WHERE tgname = 'on_new_comment';`
- **Important**: The trigger needs `app.settings.supabase_url` and `app.settings.service_role_key` configured in production
  - Run in SQL Editor: `ALTER DATABASE postgres SET app.settings.supabase_url = 'https://[PROJECT-REF].supabase.co';`
  - Run: `ALTER DATABASE postgres SET app.settings.service_role_key = 'your-service-role-key';`
- Check trigger function: `SELECT proname FROM pg_proc WHERE proname = 'handle_new_comment';`

### Error: "Edge Function doesn't respond"

- Check logs: `supabase functions logs moderator`
- Ensure function is deployed: `supabase functions list`

### Error: "Timeout calling Hugging Face"

- Model may be loading (cold start). Wait a few seconds.
- Consider using a faster model or adjusting timeout in `index.ts`

## 📝 Additional Notes

- **AI Model**: Defaults to `KoalaAI/Text-Moderation`. You can change it by configuring `HF_MODEL`
- **Moderation Threshold**: Default is `0.1`. Configure `MODERATION_THRESHOLD` to adjust
- **Security**: Trigger uses `security definer` to make HTTP calls. Edge Function uses `--no-verify-jwt` because it's called internally
- **Runtime**: Built with TypeScript/Deno for full Supabase Edge Functions compatibility

## 📄 License

This project is open source. Use it as a base for your own moderation services.

---

**Built with ❤️ using Supabase + Hugging Face**
