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
if supabase db push; then
    echo -e "${GREEN}✅ Migrations applied successfully${NC}"
else
    echo -e "${RED}❌ Failed to apply migrations${NC}"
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
echo "  1. Test by inserting a comment in your database"
echo "  2. Check logs: supabase functions logs moderator --follow"
echo "  3. View your function: supabase functions list"
echo ""

