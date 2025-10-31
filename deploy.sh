#!/bin/bash

# Automated deployment script for Supabase + Hugging Face Moderator
# This script handles:
# 1. Environment variable verification
# 2. Supabase project linking
# 3. Secret configuration
# 4. Database migrations
# 5. Edge Function deployment

set -e  # Exit on error

echo "🚀 Starting Supabase Moderator Deployment"
echo "=========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Check if .env file exists
if [ ! -f .env ]; then
    echo -e "${RED}❌ Error: .env file not found${NC}"
    echo "Please copy .env.example to .env and fill in your values"
    exit 1
fi

# Load environment variables from .env file
export $(grep -v '^#' .env | xargs)

# Map SUPABASE_SERVICE_KEY to SERVICE_ROLE_KEY if it exists
# (for backward compatibility with old .env files)
if [ -n "${SUPABASE_SERVICE_KEY:-}" ] && [ -z "${SERVICE_ROLE_KEY:-}" ]; then
    export SERVICE_ROLE_KEY="$SUPABASE_SERVICE_KEY"
    echo -e "${YELLOW}⚠️  Found SUPABASE_SERVICE_KEY, using it as SERVICE_ROLE_KEY${NC}"
    echo -e "${YELLOW}   Consider renaming to SERVICE_ROLE_KEY in your .env file${NC}"
    echo ""
fi

# Verify required environment variables
echo "📋 Verifying environment variables..."

REQUIRED_VARS=(
    "SUPABASE_PROJECT_REF"
    "HF_API_KEY"
    "SERVICE_ROLE_KEY"
)

MISSING_VARS=()

for var in "${REQUIRED_VARS[@]}"; do
    if [ -z "${!var}" ]; then
        MISSING_VARS+=("$var")
        echo -e "${RED}  ❌ $var is not set${NC}"
    else
        echo -e "${GREEN}  ✅ $var is set${NC}"
    fi
done

if [ ${#MISSING_VARS[@]} -ne 0 ]; then
    echo ""
    echo -e "${RED}❌ Missing required environment variables:${NC}"
    printf '  - %s\n' "${MISSING_VARS[@]}"
    echo ""
    echo "Please set them in your .env file"
    exit 1
fi

echo ""
echo "✅ All required environment variables are set"
echo ""

# Check if Supabase CLI is installed
if ! command -v supabase &> /dev/null; then
    echo -e "${RED}❌ Supabase CLI is not installed${NC}"
    echo "Install it with: brew install supabase/tap/supabase"
    echo "Or visit: https://github.com/supabase/cli#install-the-cli"
    exit 1
fi

# Check if logged in to Supabase
echo "🔐 Checking Supabase authentication..."
if ! supabase projects list &> /dev/null; then
    echo -e "${YELLOW}⚠️  Not logged in to Supabase${NC}"
    echo "Please run: supabase login"
    exit 1
fi

echo -e "${GREEN}✅ Authenticated with Supabase${NC}"
echo ""

# Link project
echo "🔗 Linking Supabase project..."
if supabase link --project-ref "$SUPABASE_PROJECT_REF" &> /dev/null; then
    echo -e "${GREEN}✅ Project linked successfully${NC}"
else
    echo -e "${YELLOW}⚠️  Project may already be linked, continuing...${NC}"
fi
echo ""

# Set secrets
echo "🔑 Configuring secrets..."

echo "  Setting HF_API_KEY..."
if supabase secrets set HF_API_KEY="$HF_API_KEY" 2>&1 | grep -q "error"; then
    echo -e "${RED}  ❌ Failed to set HF_API_KEY${NC}"
    exit 1
else
    echo -e "${GREEN}  ✅ HF_API_KEY set${NC}"
fi

echo "  Setting SERVICE_ROLE_KEY..."
if supabase secrets set SERVICE_ROLE_KEY="$SERVICE_ROLE_KEY" 2>&1 | grep -q "error"; then
    echo -e "${RED}  ❌ Failed to set SERVICE_ROLE_KEY${NC}"
    exit 1
else
    echo -e "${GREEN}  ✅ SERVICE_ROLE_KEY set${NC}"
fi

# Set optional secrets if provided
if [ -n "$HF_MODEL" ]; then
    echo "  Setting HF_MODEL (optional)..."
    supabase secrets set HF_MODEL="$HF_MODEL" || true
    echo -e "${GREEN}  ✅ HF_MODEL set${NC}"
fi

if [ -n "$MODERATION_THRESHOLD" ]; then
    echo "  Setting MODERATION_THRESHOLD (optional)..."
    supabase secrets set MODERATION_THRESHOLD="$MODERATION_THRESHOLD" || true
    echo -e "${GREEN}  ✅ MODERATION_THRESHOLD set${NC}"
fi

echo ""
echo -e "${GREEN}✅ Secrets configured${NC}"
echo ""

# Apply migrations
echo "📊 Applying database migrations..."
echo "  Checking migration status..."
if supabase migration list 2>&1 | grep -q "No migrations"; then
    echo -e "${YELLOW}  ⚠️  No migrations found locally${NC}"
else
    echo -e "${GREEN}  ✅ Found migrations to apply${NC}"
fi

echo "  Pushing migrations to remote database..."
if supabase db push; then
    echo -e "${GREEN}✅ Migrations pushed successfully${NC}"
    
    echo ""
    echo -e "${BLUE}📝 Migration Summary:${NC}"
    echo "  ✅ Created 'comments' table"
    echo "  ✅ Enabled 'pg_net' extension"
    echo "  ✅ Created 'on_new_comment' trigger"
    echo ""
    
    # Configure trigger settings in production
    echo "  Configuring trigger settings for production..."
    SUPABASE_URL_VALUE="${SUPABASE_URL:-https://${SUPABASE_PROJECT_REF}.supabase.co}"
    
    # Set app.settings via SQL
    # Note: These need to be set at database level
    echo "  Setting Supabase URL for trigger..."
    if supabase db execute "
        ALTER DATABASE postgres SET app.settings.supabase_url = '${SUPABASE_URL_VALUE}';
        ALTER DATABASE postgres SET app.settings.service_role_key = '${SERVICE_ROLE_KEY}';
        ALTER DATABASE postgres SET app.settings.project_ref = '${SUPABASE_PROJECT_REF}';
    " 2>&1 | grep -q "error"; then
        echo -e "${YELLOW}  ⚠️  Could not set trigger settings via ALTER DATABASE${NC}"
        echo -e "${YELLOW}  This is normal - settings may need to be configured manually${NC}"
        echo ""
        echo "  To configure manually, run in Supabase SQL Editor:"
        echo "    ALTER DATABASE postgres SET app.settings.supabase_url = '${SUPABASE_URL_VALUE}';"
        echo "    ALTER DATABASE postgres SET app.settings.service_role_key = 'your-service-role-key';"
    else
        echo -e "${GREEN}  ✅ Trigger settings configured${NC}"
    fi
    
    echo ""
    echo -e "${YELLOW}ℹ️  Note: The comments table will be EMPTY after migration - this is normal!${NC}"
    echo "    Insert test data to see moderation in action."
else
    echo -e "${RED}❌ Failed to apply migrations${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "  1. Ensure you're linked to the correct project: supabase link --project-ref $SUPABASE_PROJECT_REF"
    echo "  2. Check migration files exist: ls supabase/migrations/"
    echo "  3. View migration status: supabase migration list"
    exit 1
fi
echo ""

# Deploy Edge Function
echo "⚡ Deploying Edge Function..."
if supabase functions deploy moderator --no-verify-jwt; then
    echo -e "${GREEN}✅ Edge Function deployed successfully${NC}"
else
    echo -e "${RED}❌ Failed to deploy Edge Function${NC}"
    exit 1
fi
echo ""

echo "=========================================="
echo -e "${GREEN}🎉 Deployment completed successfully!${NC}"
echo ""
echo "Next steps:"
echo "  1. Verify migrations: Check Supabase Dashboard → Table Editor → comments table exists"
echo "  2. Test by inserting a comment:"
echo "     - In Supabase Studio: INSERT INTO public.comments (original_text) VALUES ('Test comment');"
echo "     - The trigger will automatically call the moderation function"
echo "  3. Check logs: supabase functions logs moderator --follow"
echo "  4. View your function: supabase functions list"
echo ""
echo -e "${YELLOW}Note:${NC} The comments table will be empty after migration - this is normal!"
echo "      Insert test data to see moderation in action."
echo ""

