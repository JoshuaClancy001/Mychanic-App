# Play Store Upload Guide for Mychanic Beta

## ✅ What's Ready

Your signed release AAB is ready to upload:
- **File Location**: `/Users/issamune/Desktop/Sandbox/Mychanic/build/app/outputs/bundle/release/app-release.aab`
- **File Size**: 43 MB
- **Version**: 1.0.0 (Build 1)
- **Package Name**: `com.mychanic.mychanic`

## 📱 Upload to Play Console (Internal Testing/Beta)

### Step 1: Navigate to Your App
1. Go to [Google Play Console](https://play.google.com/console)
2. Select **Mychanic.ai** from your apps list

### Step 2: Set Up Internal Testing Track
1. In the left sidebar, go to **Testing** → **Internal testing**
2. Click **Create new release**

### Step 3: Upload Your AAB
1. Click **Upload** in the App bundles section
2. Select the file: `build/app/outputs/bundle/release/app-release.aab`
3. Wait for upload and processing (may take 2-5 minutes)

### Step 4: Fill Out Release Details
1. **Release name**: "1.0.0 (Beta 1)" or similar
2. **Release notes**: Add what's new (e.g., "Initial beta release with AI-powered car diagnostics")
   - You can add notes in multiple languages or just English for now
3. Review any warnings (some can be addressed later)

### Step 5: Add Testers (Internal Testing)
1. Click **Testers** tab
2. Create an email list of testers or add individual emails
3. **Important**: Testers need a Google account
4. Save the list

### Step 6: Review and Roll Out
1. Review the release summary
2. Click **Review release**
3. Click **Start rollout to Internal testing**

### Step 7: Share Test Link
1. After rollout, you'll get a testing link (looks like: `https://play.google.com/apps/internaltest/...`)
2. Share this link with your testers
3. They'll need to:
   - Open the link on their Android device
   - Accept the invite
   - Download from Play Store

---

## 🎯 What Happens After Upload

### Google's Processing:
- **APK generation**: Google creates optimized APKs from your AAB (~5-10 minutes)
- **Security scan**: Automatic malware/policy checks (~15-30 minutes)
- **Play Protect**: Validates app safety

### Your Testing Track:
- **Internal testing**: Up to 100 testers, instant rollout
- No review needed for internal testing!

---

## 🔄 Updating Your App (Future Releases)

When you make changes and want to push an update:

```bash
# 1. Update version in pubspec.yaml
# Change: version: 1.0.1+2  (bump version number and build number)

# 2. Clean and rebuild
cd /Users/issamune/Desktop/Sandbox/Mychanic
flutter clean
flutter build appbundle --release

# 3. Upload the new AAB to Play Console
# (Same process: Testing → Internal testing → Create new release)
```

### Version Numbering:
- **Version name** (1.0.0): What users see
- **Version code** (+1, +2, +3): Internal build number (must always increase)
- Format: `version: 1.0.1+2` means version 1.0.1, build 2

---

## 📋 Before Moving to Open Beta/Production

### Required Items:
1. **App Icon** ✏️ (currently using default Flutter icon)
   - High-res: 512x512 PNG with transparency
   - Location: `android/app/src/main/res/mipmap-*/ic_launcher.png`

2. **Store Listing** (in Play Console):
   - [ ] App name and description
   - [ ] Screenshots (2-8 required):
     - Phone: 1080x1920 minimum
     - Tablet: 1200x1920 minimum (at least 2)
   - [ ] Feature graphic: 1024x500
   - [ ] Category: "Auto & Vehicles" or similar
   - [ ] Privacy policy URL
   - [ ] Contact email

3. **Content Rating**:
   - Complete the questionnaire in Play Console
   - Should be "Everyone" for a diagnostic tool

4. **App Content**:
   - Privacy policy
   - Data safety form (what data you collect)
   - Target audience

5. **Pricing & Distribution**:
   - Free or paid
   - Country availability
   - Content guidelines acceptance

---

## 🔐 Important Security Notes

### Keystore Backup (CRITICAL!)
Your signing keys are in:
- `/Users/issamune/Desktop/Sandbox/Mychanic/android/upload-keystore.jks`
- `/Users/issamune/Desktop/Sandbox/Mychanic/android/key.properties`

**⚠️ BACKUP THESE FILES!**
- Store in a secure location (password manager, encrypted drive)
- Without these, you cannot update your app in the future
- Passwords:
  - Store password: `mychanicpass123`
  - Key password: `mychanicpass123`
  - Key alias: `upload`

### What's Protected:
- ✅ These files are in `.gitignore` (won't be committed to git)
- ✅ Google manages the final signing key (Play App Signing)

---

## 🐛 Troubleshooting

### Upload Fails:
- Check package name hasn't changed
- Verify version code is higher than previous upload
- Ensure AAB is less than 150MB

### App Won't Install on Tester Devices:
- Confirm device meets minSdk (Android 5.0+)
- Check tester accepted the invite
- Try uninstalling any previous debug versions

### Build Errors on Updates:
```bash
# Clean everything
flutter clean
cd android && ./gradlew clean && cd ..
flutter pub get
flutter build appbundle --release
```

---

## 📊 Next Steps After Beta

1. **Gather feedback** from internal testers
2. **Fix bugs** and improve based on feedback
3. **Move to Closed Testing** (up to thousands of testers)
4. **Complete all store listing requirements**
5. **Submit for Production Review** (takes 3-7 days typically)

---

## 🚀 Quick Reference Commands

```bash
# Build new release AAB
cd /Users/issamune/Desktop/Sandbox/Mychanic
flutter build appbundle --release

# Output location
# build/app/outputs/bundle/release/app-release.aab

# Check app size
ls -lh build/app/outputs/bundle/release/app-release.aab

# Test release build on emulator (not recommended, use real device)
flutter install --release -d emulator-5554

# Run on real device (better for testing)
flutter devices
flutter install --release -d <DEVICE_ID>
```

---

**Good luck with your beta! 🎉**

