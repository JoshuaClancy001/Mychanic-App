# Android Play Store Deployment Guide

This guide walks through the complete process of preparing and deploying the Mychanic app to the Google Play Store.

## Prerequisites

- Google Play Console account ($25 one-time fee)
- App signing key (will be created)
- App icon assets (all required sizes)
- Screenshots for Play Store listing
- Privacy policy URL (if required)

## Step 1: App Signing Configuration

### Generate Signing Key

Create a keystore for signing your app:

```bash
keytool -genkey -v -keystore ~/mychanic-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias mychanic
```

**Important:** Store the keystore file and passwords securely. You'll need this for all future updates.

### Configure Signing in Project

1. **Create `android/key.properties`:**
```properties
storePassword=<your-store-password>
keyPassword=<your-key-password>
keyAlias=mychanic
storeFile=<path-to-keystore-file>
```

2. **Update `android/app/build.gradle.kts`:**

Add this before the `android` block:
```kotlin
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(keystorePropertiesFile.inputStream())
}
```

Update the `buildTypes` section:
```kotlin
buildTypes {
    release {
        signingConfig = signingConfigs.getByName("release")
        isMinifyEnabled = true
        isShrinkResources = true
        proguardFiles(
            getDefaultProguardFile("proguard-android-optimize.txt"),
            "proguard-rules.pro"
        )
    }
}
```

Add signing configs:
```kotlin
signingConfigs {
    create("release") {
        keyAlias = keystoreProperties["keyAlias"] as String
        keyPassword = keystoreProperties["keyPassword"] as String
        storeFile = file(keystoreProperties["storeFile"] as String)
        storePassword = keystoreProperties["storePassword"] as String
    }
}
```

3. **Add `key.properties` to `.gitignore`:**
```
android/key.properties
*.jks
*.keystore
```

## Step 2: App Icons & Assets

### Required Icon Sizes

Replace the default icons in:
- `android/app/src/main/res/mipmap-mdpi/ic_launcher.png` (48x48)
- `android/app/src/main/res/mipmap-hdpi/ic_launcher.png` (72x72)
- `android/app/src/main/res/mipmap-xhdpi/ic_launcher.png` (96x96)
- `android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png` (144x144)
- `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png` (192x192)

You can use a tool like [App Icon Generator](https://www.appicon.co/) to generate all sizes from a single 1024x1024 image.

### Feature Graphic (Optional)

Create a 1024x500 feature graphic for the Play Store listing.

## Step 3: Update Version Information

In `pubspec.yaml`:
```yaml
version: 1.0.0+1
```

Format: `<version-name>+<version-code>`

- **version-name**: Display version (e.g., "1.0.0")
- **version-code**: Build number - must increment for each release

For future updates, increment the version code:
- 1.0.0+1 → 1.0.1+2 → 1.1.0+3, etc.

## Step 4: Build the App Bundle

Build the release app bundle:

```bash
flutter build appbundle --release
```

Output location: `build/app/outputs/bundle/release/app-release.aab`

## Step 5: Test the Release Build

Before uploading to Play Store, test the release build:

```bash
# Install on connected device/emulator
flutter install --release

# Or build and install APK
flutter build apk --release
adb install build/app/outputs/flutter-apk/app-release.apk
```

**Test checklist:**
- ✅ App launches successfully
- ✅ All features work correctly
- ✅ Network requests work
- ✅ Database operations work
- ✅ UI displays correctly on tablets
- ✅ No crashes or errors
- ✅ Performance is acceptable

## Step 6: Play Store Console Setup

### Create New App

1. Go to [Google Play Console](https://play.google.com/console)
2. Click "Create app"
3. Fill in:
   - App name: Mychanic
   - Default language: English
   - App/Game: App
   - Free/Paid: Free (or Paid)
   - Declarations: Accept terms

### Complete Store Listing

Required information:
- **App name**: Mychanic
- **Short description**: Up to 80 characters
- **Full description**: Up to 4000 characters
- **Graphic assets**:
  - App icon (512x512)
  - Feature graphic (1024x500) - optional
  - Screenshots (at least 2, up to 8)
    - Phone: 16:9 or 9:16, min 320px, max 3840px
    - Tablet: 16:9 or 9:16, min 320px, max 3840px

### Content Rating

Complete the content rating questionnaire. For an automotive diagnostic app:
- Choose "Education" or "Tools" category
- Answer questions honestly
- Most likely will receive "Everyone" rating

### Privacy Policy

If your app collects user data, you need a privacy policy URL.

### Target Audience

- Select appropriate age ranges
- Indicate if it's designed for children

## Step 7: App Content & Compliance

### Data Safety

Complete the data safety section:
- What data is collected?
- How is data used?
- Is data shared with third parties?
- Security practices

### App Access

- Set up restricted content (if any)
- Configure app categories

## Step 8: Upload App Bundle

1. Go to "Release" → "Production" (or "Testing" for internal testing)
2. Click "Create new release"
3. Upload the `app-release.aab` file
4. Add release notes (what's new in this version)
5. Review and start rollout

### Release Tracks

- **Internal testing**: Up to 100 testers
- **Closed testing**: Specific user groups
- **Open testing**: Open beta program
- **Production**: Public release

## Step 9: Review Process

Google will review your app (usually 1-7 days). Common issues:

- **Policy violations**: Check Play Store policies
- **Privacy policy missing**: If you collect user data
- **Content rating issues**: Ensure questionnaire is accurate
- **Technical issues**: Crash on launch, etc.

## Step 10: Monitor & Maintain

### App Performance

Monitor in Play Console:
- Crashes & ANRs (Application Not Responding)
- User ratings and reviews
- App analytics

### Updates

For each update:
1. Increment version code in `pubspec.yaml`
2. Update release notes
3. Build new app bundle
4. Upload to Play Console
5. Submit for review

## Troubleshooting

### Build Issues

**Error: "Execution failed for task ':app:signReleaseBundle'"**
- Check that `key.properties` exists and has correct values
- Verify keystore file path is correct

**Error: "Keystore file does not exist"**
- Ensure path in `key.properties` is absolute or relative to `android/` directory
- Or use absolute path

### Play Store Issues

**App rejected for "Deceptive Behavior"**
- Ensure app does what it claims
- All features mentioned in description must work

**App rejected for "Missing Privacy Policy"**
- If you use Supabase or collect any data, you need a privacy policy
- Host it online and provide URL in Play Console

## Resources

- [Play Store Policy Center](https://play.google.com/about/developer-content-policy/)
- [App Bundle Format](https://developer.android.com/guide/app-bundle)
- [Flutter Deployment Docs](https://docs.flutter.dev/deployment/android)

## Quick Checklist

Before submitting to Play Store:

- [ ] Signing key created and secured
- [ ] `key.properties` configured
- [ ] App icons replaced in all densities
- [ ] Version code incremented
- [ ] App bundle built successfully
- [ ] Release build tested on real device
- [ ] Store listing completed
- [ ] Screenshots prepared
- [ ] Privacy policy (if needed)
- [ ] Content rating completed
- [ ] Data safety information provided

Good luck with your Play Store submission! 🚀

