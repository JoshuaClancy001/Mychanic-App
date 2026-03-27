#!/bin/bash

# Mychanic - Build Script for Google Play Store (Android)

echo "🔧 Building Mychanic for Google Play..."

# Read environment variables from .env file
if [ ! -f ".env" ]; then
    echo "❌ Error: .env file not found!"
    echo "Please create a .env file with your API keys."
    exit 1
fi

# Load environment variables
source .env

# Verify required variables are set
if [ -z "$OPENAI_API_KEY" ] || [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ] || [ -z "$LOKI_HOST" ] || [ -z "$LOKI_USERNAME" ] || [ -z "$LOKI_API_KEY" ]; then
    echo "❌ Error: Missing required environment variables!"
    echo "Please ensure .env contains: OPENAI_API_KEY, SUPABASE_URL, SUPABASE_ANON_KEY, LOKI_HOST, LOKI_USERNAME, LOKI_API_KEY"
    exit 1
fi

echo "✅ Environment variables loaded"

# Clean previous builds
echo "🧹 Cleaning previous builds..."
flutter clean

# Get dependencies
echo "📦 Getting dependencies..."
flutter pub get

# Build Android release with dart-defines
echo "🚀 Building Android release..."
flutter build appbundle --release \
  --dart-define=OPENAI_API_KEY="$OPENAI_API_KEY" \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=LOKI_HOST="$LOKI_HOST" \
  --dart-define=LOKI_USERNAME="$LOKI_USERNAME" \
  --dart-define=LOKI_API_KEY="$LOKI_API_KEY" \
  --dart-define=ENVIRONMENT=production

if [ $? -eq 0 ]; then
    echo "✅ Build successful!"
    echo ""
    echo "📱 Next steps:"
    echo "1. Upload build/app/outputs/bundle/release/app-release.aab to Google Play Console"
else
    echo "❌ Build failed!"
    exit 1
fi
