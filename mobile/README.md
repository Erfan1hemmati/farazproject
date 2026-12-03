# FARAZ Mobile (Flutter)

Persian-first, RTL Flutter app for FARAZ.

```bash
flutter pub get

# Web / desktop
flutter run -d chrome \
  --dart-define=API_BASE_URL=http://localhost:8000/api/v1 \
  --dart-define=WS_BASE_URL=ws://localhost:8080/ws

# Android emulator (10.0.2.2 is applied automatically for localhost)
flutter run -d <device> \
  --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

If pub.dev is unreachable in your network, use a mirror, e.g.
`PUB_HOSTED_URL=https://pub.flutter-io.cn flutter pub get`.

## Quality

```bash
flutter analyze   # no issues
flutter test      # 32 tests
```

## Structure

`lib/core` holds the design system, routing, networking, storage and utilities.
`lib/features` is organised by product domain; `lib/shared` holds typed models,
API repositories, Riverpod providers and cross-feature cards.

Design tokens: blue `#246BFE`, electric `#13B9FF`, accent blue `#2F7BFF`,
sky blue `#35C2FF`; dark mode uses neutral true-black surfaces (`#000000`,
`#121212`, `#18181B`) with no navy/violet tint. Yekan Bakh fonts are bundled;
Jalali dates and Persian digits are computed locally.

## Local demo

Onboarding is stored locally. Use any seeded mobile (e.g. `09120000000`) and the
dev OTP shown on screen (`123456`). The OTP screen labels this as development
mode; production turns it off with `DEV_MODE=false`.
