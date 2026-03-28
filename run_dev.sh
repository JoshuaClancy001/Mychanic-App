#!/bin/bash

# Mychanic - Local Development Run Script
# Use this instead of plain 'flutter run'

if [ ! -f ".env" ]; then
    echo "❌ Error: .env file not found!"
    exit 1
fi

source .env

if [ -z "$OPENAI_API_KEY" ] || [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ] || [ -z "$LOKI_HOST" ] || [ -z "$LOKI_USERNAME" ] || [ -z "$LOKI_API_KEY" ]; then
    echo "❌ Error: Missing required environment variables in .env"
    exit 1
fi

flutter run \
  --dart-define=OPENAI_API_KEY="$OPENAI_API_KEY" \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=LOKI_HOST="$LOKI_HOST" \
  --dart-define=LOKI_USERNAME="$LOKI_USERNAME" \
  --dart-define=LOKI_API_KEY="$LOKI_API_KEY" \
  --dart-define=PROMETHEUS_REMOTE_WRITE_URL="$PROMETHEUS_REMOTE_WRITE_URL" \
  --dart-define=PROMETHEUS_USERNAME="$PROMETHEUS_USERNAME" \
  --dart-define=PROMETHEUS_PASSWORD="$PROMETHEUS_PASSWORD" \
  --dart-define=ENVIRONMENT=development \
  "$@"
