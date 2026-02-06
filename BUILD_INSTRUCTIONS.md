# Building for TestFlight - Environment Variables Fix

## The Problem
The `.env` file is excluded from production builds (correctly, for security), which means TestFlight builds don't have access to your Supabase API keys. This causes the "Cloud sync failed, showing local data" error.

## The Solution
We now use **dart-define** to inject environment variables at build time (industry standard approach used by companies like Slack, Uber, etc.).

---

## Quick Start (Automated)

### Option 1: Use the Build Script (Easiest)
```bash
./build_release.sh
```

This script will:
1. Load environment variables from `.env`
2. Clean previous builds
3. Build iOS release with variables injected
4. Show next steps for Xcode upload

---

## Manual Build (Alternative)

### Step 1: Build with dart-define
```bash
flutter build ios --release \
  --dart-define=OPENAI_API_KEY="YOUR_OPENAI_KEY_HERE" \
  --dart-define=SUPABASE_URL="https://opqgdonllgbvwavfxhhs.supabase.co/" \
  --dart-define=SUPABASE_ANON_KEY="YOUR_SUPABASE_ANON_KEY_HERE"
```

### Step 2: Archive in Xcode
1. Open `ios/Runner.xcworkspace` in Xcode
2. Select **Product > Archive**
3. When archive completes, click **Distribute App**
4. Choose **TestFlight & App Store**
5. Follow the prompts to upload

---

## How It Works

### Development (Simulator)
- Uses `.env` file (fast, no build flags needed)
- Just run `flutter run` as normal

### Production (TestFlight/App Store)
- Uses `--dart-define` flags (secure, variables baked into binary)
- `.env` file is NOT included in the build
- API keys are injected at compile time

### Code Changes
The `EnvironmentConfig` class now checks for variables in this order:
1. **dart-define** (production) 
2. **`.env` file** (development fallback)

```dart
static String get supabaseUrl {
  // Try dart-define first (production)
  const dartDefineUrl = String.fromEnvironment('SUPABASE_URL');
  if (dartDefineUrl.isNotEmpty) {
    return dartDefineUrl;
  }
  
  // Fallback to .env (development)
  final url = dotenv.env['SUPABASE_URL'];
  return url;
}
```

---

## Troubleshooting

### ❌ "Cloud sync failed" still appears
1. Make sure you used `--dart-define` flags when building
2. Verify environment variables are correct (no typos)
3. Check that Supabase URL ends with `/`

### ❌ Build script fails
```bash
# Check if .env exists
ls -la .env

# Make script executable
chmod +x build_release.sh

# Verify environment variables load
source .env && echo $SUPABASE_URL
```

### ❌ Xcode upload fails
1. Make sure you're logged in to your Apple Developer account in Xcode
2. Check that bundle identifier matches your App Store Connect app
3. Increment build number in `pubspec.yaml` (version: 1.0.0+2, +3, etc.)

---

## CI/CD Integration (GitHub Actions, etc.)

If you use CI/CD, store secrets in your CI platform and inject them:

```yaml
# Example GitHub Actions
- name: Build iOS
  run: |
    flutter build ios --release \
      --dart-define=OPENAI_API_KEY="${{ secrets.OPENAI_API_KEY }}" \
      --dart-define=SUPABASE_URL="${{ secrets.SUPABASE_URL }}" \
      --dart-define=SUPABASE_ANON_KEY="${{ secrets.SUPABASE_ANON_KEY }}"
```

---

## Security Best Practices ✅

- ✅ `.env` is in `.gitignore` (API keys never committed to git)
- ✅ Production builds use `--dart-define` (variables baked into binary)
- ✅ Development uses `.env` (fast iteration, no build flags needed)
- ✅ Supabase keys are anon keys (safe to embed in mobile apps)

This is the **industry standard approach** used by major apps!

