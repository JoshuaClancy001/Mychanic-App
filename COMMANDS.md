# Quick Commands

## Start App on Tablet Emulator

```bash
cd /Users/issamune/Desktop/Sandbox/Mychanic && flutter run -d emulator-5554
```

If the tablet emulator is not running, first launch it:

```bash
flutter emulators --launch Pixel_Tablet_API_36
```

Then wait about 20-30 seconds for it to boot, then run:

```bash
cd /Users/issamune/Desktop/Sandbox/Mychanic && flutter run -d emulator-5554
```

## List Available Devices

```bash
flutter devices
```

## Clean and Rebuild

```bash
cd /Users/issamune/Desktop/Sandbox/Mychanic
flutter clean
flutter pub get
flutter run -d emulator-5554
```

