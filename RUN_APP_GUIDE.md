# Running SAM App - Quick Guide

## 1. Run on Your Phone (APK)

### Prerequisites
- Free disk space (NDK + build needs ~2–3 GB)
- If APK build fails with "not enough space", free disk space and retry

### Build the APK
```bash
flutter build apk
flutter build apk --debug
```

### APK location (after build completes)
```
E:\SAM\sam\build\app\outputs\flutter-apk\app-release.apk
```

### Install on your phone
1. **Transfer the APK** to your phone:
   - USB cable: Copy `app-release.apk` to your phone
   - Or use Google Drive / email / AirDroid

2. **Enable "Install from unknown sources"** on your phone:
   - Settings → Security → Enable "Unknown sources" or "Install unknown apps"
   - Allow your file manager or browser to install apps

3. **Open the APK** on your phone and tap "Install"

### Or run directly on connected phone
1. Connect your phone via USB
2. Enable **USB debugging** (Settings → Developer options)
3. Run: `flutter run` (picks the connected device)

---

## 2. Run in Android Studio

1. **Open the project**
   - Android Studio → File → Open
   - Select folder: `E:\SAM\sam`

2. **Wait for Gradle sync** to finish

3. **Select a device**
   - Top toolbar: Choose a device (Emulator or physical device)
   - Or: Tools → Device Manager to create/start an emulator

4. **Run the app**
   - Click the green **Run** button (▶), or press `Shift+F10`

---

## 3. Run from Terminal

| Command | What it does |
|---------|--------------|
| `flutter run` | Run on first available device (phone/emulator) |
| `flutter run -d <device-id>` | Run on specific device |
| `flutter run -d chrome` | Run in Chrome browser |
| `flutter run -d windows` | Run on Windows (needs Developer Mode) |
| `flutter devices` | List connected devices |
| `flutter build apk` | Build APK for phone |

### If Windows run fails
Enable **Developer Mode**: `start ms-settings:developers` → Turn on Developer Mode

---

## 4. Run in Chrome (quick preview)

```bash
flutter run -d chrome
```

Opens the app in your browser—good for quick testing.
