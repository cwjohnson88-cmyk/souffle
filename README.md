# Soufflé

Recipe, menu and catering software for caterers and private chefs.
Flutter — Android and Windows today; iOS and macOS to follow.

*compose to perfection*

## Building

```bash
cd app
flutter pub get
flutter run                 # or: flutter build apk / windows / ios / macos
```

Fonts (Marcellus, Spectral) and the brand artwork are committed under
`app/fonts/` and `app/assets/icon/`. Both fonts are SIL OFL; licences are
alongside them.

## AI features

The app ships with **no API key**. Each install supplies its own under
**More → AI features**, or you can bake one in for a personal build:

```bash
flutter build apk --release --dart-define=GEMINI_KEY=your_key_here
```

Client builds should be made *without* that flag, so each client spends
their own quota.

## Before release

- Release signing: `android/app/build.gradle.kts` still points the release
  config at the debug keystore. Replace it with a real one.
- Revoke the API key that appears in this repository's early history.
