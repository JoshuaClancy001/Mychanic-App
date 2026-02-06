# Mychanic

Automotive diagnostic assistant app built with Flutter, OpenAI, and Supabase.

## Platform Support

- ✅ iOS (iPad/iPhone)
- ✅ Android (Phone & Tablet)

## Getting Started

### Prerequisites

- Flutter SDK 3.9.0+ (currently using 3.35.2)
- Dart SDK 3.9.0+
- Android Studio with Android SDK
- Xcode (for iOS development)
- `.env` file with required API keys (see Environment Setup below)

### Environment Setup

Create a `.env` file in the project root with the following variables:

```env
OPENAI_API_KEY=your_openai_api_key
SUPABASE_URL=your_supabase_url
SUPABASE_ANON_KEY=your_supabase_anon_key
```

### Running the App

#### iOS

```bash
flutter run -d ios
```

Or open `ios/Runner.xcworkspace` in Xcode.

#### Android

**Using Tablet Emulator (Recommended):**
```bash
# Launch the tablet emulator
flutter emulators --launch Pixel_Tablet_API_36

# Run the app
flutter run -d Pixel_Tablet_API_36
```

**Using Phone Emulator:**
```bash
flutter emulators --launch Medium_Phone_API_36.0
flutter run -d Medium_Phone_API_36.0
```

**On Physical Device:**
```bash
flutter devices  # List available devices
flutter run -d <device_id>
```

## Android Setup & Configuration

### Android Emulator Setup

#### Creating a Tablet Emulator

1. **Via Command Line:**
```bash
export JAVA_HOME=/Applications/Android\ Studio.app/Contents/jbr/Contents/Home
/Users/issamune/Library/Android/sdk/cmdline-tools/latest/bin/avdmanager create avd \
  -n "Pixel_Tablet_API_36" \
  -k "system-images;android-36;google_apis_playstore;arm64-v8a" \
  -d "pixel_tablet" \
  --force
```

2. **Via Android Studio:**
   - Open Android Studio
   - Go to Tools > Device Manager
   - Click "Create Device"
   - Select "Tablet" category
   - Choose "Pixel Tablet" or "10.1" WXGA Tablet"
   - Select system image (API 36 recommended)
   - Finish creation

#### Available Emulators

List all available emulators:
```bash
flutter emulators
```

Currently configured:
- `Pixel_Tablet_API_36` - Pixel Tablet (Android 16, API 36) ⭐ Recommended for tablet testing
- `Medium_Phone_API_36.0` - Medium Phone (Android 16, API 36)

### Android Build Configuration

The Android build is configured with:

- **Min SDK:** 21 (Android 5.0 Lollipop)
- **Target SDK:** 34 (Android 14)
- **Application ID:** `com.mychanic.mychanic`
- **MultiDex:** Enabled
- **Tablet Support:** Yes
- **ProGuard:** Configured for release builds

### Testing on Android Emulator

1. **Start the emulator:**
```bash
flutter emulators --launch Pixel_Tablet_API_36
```

2. **Wait for emulator to boot** (usually 20-30 seconds)

3. **Verify device is connected:**
```bash
flutter devices
```

4. **Run the app:**
```bash
flutter run -d Pixel_Tablet_API_36
```

Or simply:
```bash
flutter run  # Flutter will auto-select the connected device
```

### Building for Release

#### Debug APK
```bash
flutter build apk --debug
```

#### Release APK (for testing)
```bash
flutter build apk --release
```

#### App Bundle (for Play Store)
```bash
flutter build appbundle --release
```

The output will be at: `build/app/outputs/bundle/release/app-release.aab`

## Play Store Preparation

### Current Status

✅ Android project structure created
✅ Build configuration configured
✅ Permissions added (Internet, Network State)
✅ Tablet support enabled
✅ ProGuard rules configured
✅ MultiDex enabled
✅ Version code/name set (1.0.0+1)

### Still Needed for Play Store Release

1. **App Signing:**
   - Generate a signing key
   - Configure `android/key.properties`
   - Update `android/app/build.gradle.kts` to use signing config

2. **App Icons:**
   - Replace default launcher icons in `android/app/src/main/res/mipmap-*/`
   - Ensure all density variants (mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi)

3. **Play Store Listing:**
   - App name, description, screenshots
   - Privacy policy URL
   - Content rating

4. **Testing:**
   - Test on various Android devices/tablets
   - Test on different API levels
   - Performance testing

See `ANDROID_DEPLOYMENT.md` for detailed Play Store deployment guide.

## Project Structure

```
lib/
├── app.dart                 # Main app widget
├── main.dart               # App entry point
├── models/                 # Data models
├── providers/             # Riverpod state providers
├── screens/               # UI screens
├── services/              # Business logic services
├── utils/                 # Utilities (router, theme, validators)
└── widgets/               # Reusable widgets
```

## Dependencies

Key packages:
- `flutter_riverpod` - State management
- `go_router` - Navigation
- `sqflite` - Local database
- `supabase_flutter` - Cloud backend
- `dio` - HTTP client
- `connectivity_plus` - Network connectivity
- `url_launcher` - Open external URLs

## Development

### Running Tests
```bash
flutter test
```

### Code Analysis
```bash
flutter analyze
```

### Building for Different Platforms
```bash
# iOS
flutter build ios

# Android APK
flutter build apk --release

# Android App Bundle
flutter build appbundle --release
```

## Resources

- [Flutter Documentation](https://docs.flutter.dev/)
- [Android Developer Guide](https://developer.android.com/)
- [Play Store Publishing Guide](https://developer.android.com/distribute/googleplay/start)
