#!/bin/bash

# Script to serve the Moderator Edge Function locally with environment variables
# Usage: ./serve_local.sh

set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🚀 Starting Local Edge Function${NC}"
echo "=========================================="
echo ""

# Check if Supabase is running
echo "📋 Checking Supabase status..."
if ! supabase status &> /dev/null; then
    echo -e "${RED}❌ Supabase is not running${NC}"
    echo ""
    echo "Starting Supabase..."
    supabase start
    echo ""
fi

# Get local credentials
echo "🔑 Getting local credentials..."
SUPABASE_STATUS=$(supabase status 2>/dev/null)

# Extract service_role key from status
SERVICE_ROLE_KEY=$(echo "$SUPABASE_STATUS" | grep "Secret key:" | awk '{print $3}' | tr -d '\n\r')

if [ -z "$SERVICE_ROLE_KEY" ]; then
    echo -e "${RED}❌ Could not find service_role key. Is Supabase running?${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Service role key found${NC}"
echo ""

# Check for .env.local file
if [ -f .env.local ]; then
    echo "📁 Loading environment variables from .env.local..."
    # Export variables from .env.local
    export $(grep -v '^#' .env.local | grep -v '^$' | xargs)
    echo -e "${GREEN}✅ Variables loaded from .env.local${NC}"
else
    echo -e "${YELLOW}⚠️  .env.local not found, checking .env...${NC}"
    
    if [ ! -f .env ]; then
        echo -e "${RED}❌ No .env file found${NC}"
        echo "Please create .env.local or .env with:"
        echo "  HF_API_KEY=your_huggingface_api_key"
        echo "  SUPABASE_URL=http://127.0.0.1:54321"
        echo "  SERVICE_ROLE_KEY=your_local_service_role_key"
        exit 1
    fi
    
    # Load from .env
    echo "📁 Loading environment variables from .env..."
    export $(grep -v '^#' .env | grep -v '^$' | xargs)
    echo -e "${GREEN}✅ Variables loaded from .env${NC}"
fi

# Override with local values
export SUPABASE_URL=http://127.0.0.1:54321
export SERVICE_ROLE_KEY="$SERVICE_ROLE_KEY"

# Verify required variables
echo ""
echo "🔍 Verifying environment variables..."

MISSING_VARS=()

if [ -z "${HF_API_KEY:-}" ]; then
    MISSING_VARS+=("HF_API_KEY")
    echo -e "${RED}  ❌ HF_API_KEY is not set${NC}"
else
    echo -e "${GREEN}  ✅ HF_API_KEY is set${NC}"
fi

if [ -z "${SUPABASE_URL:-}" ]; then
    MISSING_VARS+=("SUPABASE_URL")
    echo -e "${RED}  ❌ SUPABASE_URL is not set${NC}"
else
    echo -e "${GREEN}  ✅ SUPABASE_URL is set (${SUPABASE_URL})${NC}"
fi

if [ -z "${SERVICE_ROLE_KEY:-}" ]; then
    MISSING_VARS+=("SERVICE_ROLE_KEY")
    echo -e "${RED}  ❌ SERVICE_ROLE_KEY is not set${NC}"
else
    echo -e "${GREEN}  ✅ SERVICE_ROLE_KEY is set${NC}"
fi

if [ ${#MISSING_VARS[@]} -ne 0 ]; then
    echo ""
    echo -e "${RED}❌ Missing required environment variables:${NC}"
    printf '  - %s\n' "${MISSING_VARS[@]}"
    exit 1
fi

echo ""
echo "=========================================="
echo -e "${GREEN}✅ All checks passed!${NC}"
echo ""
echo "Starting Edge Function..."
echo ""
echo -e "${BLUE}Function will be available at:${NC}"
echo "  http://localhost:54321/functions/v1/moderator"
echo ""
echo -e "${BLUE}Test with:${NC}"
echo '  curl --location "http://localhost:54321/functions/v1/moderator" \'
echo '    --header "Content-Type: application/json" \'
echo '    --data '\''{"record": {"id": "550e8400-e29b-41d4-a716-446655440000", "original_text": "Test comment", "moderation_status": "pending"}}'\'
echo ""
echo -e "${BLUE}Hot Reload:${NC}"
echo "  ✅ The function automatically reloads when you edit files"
echo "  ✅ Just save your changes and test again - no restart needed!"
echo ""
echo -e "${BLUE}Logs:${NC}"
echo "  ✅ All logs will appear here (including HF API results)"
echo "  ✅ Watch for [HF], [Moderation], [Database] tags"
echo ""
echo -e "${YELLOW}Press Ctrl+C to stop the server${NC}"
echo ""
echo "=========================================="
echo ""

# Create temporary env file for supabase functions serve
TEMP_ENV_FILE=$(mktemp)
echo "HF_API_KEY=${HF_API_KEY}" > "$TEMP_ENV_FILE"
echo "SUPABASE_URL=${SUPABASE_URL}" >> "$TEMP_ENV_FILE"
echo "SERVICE_ROLE_KEY=${SERVICE_ROLE_KEY}" >> "$TEMP_ENV_FILE"

# Optional variables
if [ -n "${HF_MODEL:-}" ]; then
    echo "HF_MODEL=${HF_MODEL}" >> "$TEMP_ENV_FILE"
fi

if [ -n "${MODERATION_THRESHOLD:-}" ]; then
    echo "MODERATION_THRESHOLD=${MODERATION_THRESHOLD}" >> "$TEMP_ENV_FILE"
fi

# Start the function with the env file
trap "rm -f $TEMP_ENV_FILE; exit" INT TERM

supabase functions serve moderator --no-verify-jwt --env-file "$TEMP_ENV_FILE"

# Cleanup
rm -f "$TEMP_ENV_FILE"

