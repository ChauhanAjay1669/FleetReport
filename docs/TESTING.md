# FleetReport Testing Guide

## Backend Automated Tests

```bash
cd backend
npm ci
npm run lint
npm test
```

Covers:
- Driver login, invalid PIN, inactive driver, expired JWT token.
- Exit validation, active trip conflict, occupied vehicle conflict, Cloudinary cleanup on DB conflict.
- Entry validation, no active trip, invalid odometer reading, atomic duplicate entry prevention.
- Security: unauthorized access, cross-driver trip isolation (`403`), magic-byte image validation, no secret/stack leaks.

## Flutter Automated Tests

```bash
cd mobile
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Covers:
- IST (`Asia/Kolkata`) date/time formatting.
- WhatsApp/Share Sheet report formatting.
- Login screen validation and PIN visibility toggle widget tests.

## OPPO A79 5G Real-Device Checklist

1. Enable **Install unknown apps** if installing the APK directly.
2. Open FleetReport and sign in with a seeded Driver ID and PIN.
3. Grant **Camera** permission when starting Vehicle Exit.
4. Capture meter photo, verify preview/retake/remove, and submit Exit.
5. Verify active trip appears on Home, then submit Vehicle Entry with a second photo.
6. Tap **Share Report** and select a WhatsApp group manually in the Android Share Sheet.
