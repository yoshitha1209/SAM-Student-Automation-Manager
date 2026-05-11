# Firebase Setup for SAM

This app uses Firebase Firestore for authentication and OTP storage. Follow these steps to connect to your own Firebase project.

## Option 1: FlutterFire CLI (Recommended)

1. **Install Firebase CLI** (if not already installed):
   ```bash
   npm install -g firebase-tools
   ```

2. **Sign in to Firebase**:
   ```bash
   firebase login
   ```

3. **Configure FlutterFire** in the project directory:
   ```bash
   dart run flutterfire_configure
   ```

   This will:
   - Create a Firebase project or link to an existing one
   - Register Android and iOS apps
   - Generate `lib/firebase_options.dart`
   - Download and place `android/app/google-services.json`
   - Download and place `ios/Runner/GoogleService-Info.plist`

4. **Enable Firestore** in [Firebase Console](https://console.firebase.google.com):
   - Open your project → Build → Firestore Database
   - Click "Create database" (Start in test mode for development)

## Option 2: Manual Setup

### Android

1. Go to [Firebase Console](https://console.firebase.google.com) → Create/select project
2. Add an Android app with package name: `com.example.sam`
3. Download `google-services.json` and place it in `android/app/`
4. Replace the existing template file

### iOS

1. In Firebase Console, add an iOS app with bundle ID: `com.example.sam`
2. Download `GoogleService-Info.plist`
3. Place it in `ios/Runner/` (replace the existing template)
4. Ensure it is added to the Runner target in Xcode (already configured)

### Firestore

1. In Firebase Console → Firestore Database → Create database
2. Start in **test mode** for development (relaxed rules)
3. For production, configure proper security rules

## Firestore Collections

The app uses these collections:

- **users** – User credentials (email, password, role)
- **password_otps** – Temporary OTPs for password reset

## Security Notes

- The template config files contain placeholder values; replace them with real config from Firebase Console
- Never commit API keys or secrets to public repositories
- Configure Firestore security rules before production deployment
- Consider using Firebase Authentication instead of storing passwords in Firestore for production apps
