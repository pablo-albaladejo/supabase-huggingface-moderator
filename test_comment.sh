#!/bin/bash

# Script to test moderation by inserting a comment and watching it get moderated

echo "🧪 Testing Moderation System"
echo "============================"
echo ""

# Check if we're testing local or production
if [ -z "$1" ]; then
  echo "Usage: ./test_comment.sh [local|production]"
  echo ""
  echo "Local example:"
  echo "  ./test_comment.sh local"
  echo ""
  echo "Production example:"
  echo "  ./test_comment.sh production"
  exit 1
fi

if [ "$1" = "local" ]; then
  SUPABASE_URL="http://127.0.0.1:54321"
  echo "📍 Testing locally"
elif [ "$1" = "production" ]; then
  if [ -z "$SUPABASE_PROJECT_REF" ]; then
    echo "❌ Error: SUPABASE_PROJECT_REF not set"
    echo "Set it in your .env or export it"
    exit 1
  fi
  SUPABASE_URL="https://${SUPABASE_PROJECT_REF}.supabase.co"
  echo "📍 Testing production"
else
  echo "❌ Error: Must be 'local' or 'production'"
  exit 1
fi

echo "🌐 Supabase URL: $SUPABASE_URL"
echo ""

# Generate a test comment
COMMENT_TEXT="${2:-This is a test comment to moderate}"

echo "📝 Inserting comment: \"$COMMENT_TEXT\""
echo ""

# Insert comment via SQL (you'll need to do this manually or via Supabase Studio)
echo "👉 Please run this SQL in Supabase Studio:"
echo ""
echo "INSERT INTO public.comments (original_text)"
echo "VALUES ('$COMMENT_TEXT');"
echo ""
echo "Then check the table - the moderation_status should update automatically!"
echo ""
echo "Or check logs:"
echo "  supabase functions logs moderator --follow"

