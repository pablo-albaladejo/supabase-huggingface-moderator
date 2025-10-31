# Setup Guide

This guide will walk you through setting up the Supabase + Hugging Face Moderator project step by step.

## Prerequisites

Before you begin, make sure you have:

1. **Supabase Account**: Sign up at [app.supabase.com](https://app.supabase.com)
2. **Hugging Face Account**: Sign up at [huggingface.co](https://huggingface.co)
3. **Supabase CLI**: Install it following the instructions below

## Step 1: Install Supabase CLI

### macOS (Homebrew)
```bash
brew install supabase/tap/supabase
```

### Other platforms
Visit [Supabase CLI Installation](https://github.com/supabase/cli#install-the-cli)

### Verify installation
```bash
supabase --version
```

## Step 2: Create Supabase Project

1. Go to [app.supabase.com](https://app.supabase.com)
2. Click **"New Project"**
3. Fill in:
   - **Name**: Your project name (e.g., "text-moderation")
   - **Database Password**: Choose a strong password (save it!)
   - **Region**: Choose closest to you
4. Click **"Create new project"**
5. Wait for project to be ready (~2 minutes)

## Step 3: Get Supabase Credentials

Once your project is ready, you need to get these values:

### 3.1 Project Reference ID

1. In your Supabase Dashboard, look at the URL: `https://app.supabase.com/project/[YOUR-PROJECT-REF]`
2. Copy the `[YOUR-PROJECT-REF]` part (it's a long alphanumeric string)

### 3.2 Supabase URL

1. Go to **Settings** → **API**
2. Copy the **Project URL** (looks like: `https://[YOUR-PROJECT-REF].supabase.co`)

### 3.3 Service Role Key

1. Go to **Settings** → **API**
2. Find the **service_role** key (⚠️ **NOT** the `anon` key)
3. Click **"Reveal"** and copy it
4. ⚠️ **Keep this secret!** This key has admin privileges

### 3.4 (Optional) Anon Key

1. In the same **Settings** → **API** page
2. Copy the **anon** `public` key (for client-side access)

## Step 4: Get Hugging Face API Key

1. Go to [huggingface.co/settings/tokens](https://huggingface.co/settings/tokens)
2. Click **"New token"**
3. Give it a name (e.g., "supabase-moderator")
4. Select **"Read"** permission
5. Click **"Generate token"**
6. Copy the token (you won't see it again!)

## Step 5: Configure Environment Variables

1. Copy the example file:
   ```bash
   cp .env.example .env
   ```

2. Edit `.env` and fill in your values:
   ```bash
   # Open in your editor
   nano .env
   # or
   code .env
   ```

3. Fill in these values from Steps 3 and 4:
   ```
   SUPABASE_PROJECT_REF=[YOUR-PROJECT-REF]
   SUPABASE_URL=https://[YOUR-PROJECT-REF].supabase.co
   SERVICE_ROLE_KEY=your_service_role_key_here
   HF_API_KEY=your_huggingface_api_key_here
   ```

## Step 6: Login to Supabase CLI

```bash
supabase login
```

This will open your browser to authenticate.

## Step 7: Initialize and Link Project

```bash
# If not already initialized
supabase init

# Link to your project
supabase link --project-ref [YOUR-PROJECT-REF]
```

## Step 8: Local Development (Optional)

To test locally before deploying:

```bash
# Start local Supabase
supabase start

# This will show you local URLs for:
# - API URL: http://localhost:54321
# - Studio (Dashboard): http://localhost:54323
```

### Test Locally

1. Open Studio: `http://localhost:54323`
2. Go to **Table Editor** → **comments**
3. Insert a test comment:
   ```sql
   INSERT INTO public.comments (original_text)
   VALUES ('This is a test comment');
   ```
4. Watch the moderation status update automatically!

## Step 9: Deploy to Production

### Automated Deployment

```bash
# Make script executable (first time only)
chmod +x deploy.sh

# Run deployment
./deploy.sh
```

The script will:
1. ✅ Verify environment variables
2. ✅ Link Supabase project
3. ✅ Set secrets (API keys)
4. ✅ Apply database migrations
5. ✅ Deploy Edge Function

### Manual Deployment

If you prefer manual steps:

```bash
# 1. Set secrets
supabase secrets set HF_API_KEY=your_api_key_here
supabase secrets set SERVICE_ROLE_KEY=your_service_role_key_here

# 2. Apply migrations
supabase db push

# 3. Deploy function
supabase functions deploy moderator --no-verify-jwt
```

## Step 10: Verify Deployment

1. **Check function is deployed:**
   ```bash
   supabase functions list
   ```

2. **View logs:**
   ```bash
   supabase functions logs moderator --follow
   ```

3. **Test with a comment:**
   - Go to Supabase Dashboard → **Table Editor** → **comments**
   - Insert a new comment
   - Check that `moderation_status` changes from `pending` to `approved` or `rejected`

## Troubleshooting

### "Missing required environment variables"
- Make sure `.env` file exists and has all required variables
- Check that variable names match exactly (case-sensitive)

### "Not logged in to Supabase"
- Run `supabase login` again

### "Project already linked"
- This is OK, the script will continue

### "Failed to set secret"
- Check that your values don't have extra quotes or spaces
- Verify you have access to the project

### "Function deployment failed"
- Check logs: `supabase functions logs moderator`
- Verify all secrets are set: `supabase secrets list`

## Next Steps

- ✅ Your moderation service is now live!
- 📚 Read [README.md](./README.md) for more details
- 🧪 Run tests: `deno test tests/`
- 📊 Monitor logs: `supabase functions logs moderator --follow`

---

**Need help?** Check the [README.md](./README.md) for more information or troubleshooting tips.

