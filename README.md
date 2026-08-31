# Soufflé

Recipe, menu and catering software for caterers and private chefs.
Flutter — Android and Windows today; iOS and macOS to follow.

*compose to perfection*

This is a **personal build**. It has not been uploaded to Google Play yet.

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

## Signing

Release builds use the upload keystore wired in `app/android/app/build.gradle.kts`.
The passwords live in `app/android/key.properties`, which is git-ignored.
Keep `key.properties` and the `.jks` file off GitHub and back them up privately.

## Building on a Mac (iOS / macOS)

The `ios/` and `macos/` folders are scaffolded and committed, with the
bundle id `com.practicalpath.souffle`, the display name and the app icons
already set. On the Mac:

```bash
git clone https://github.com/cwjohnson88-cmyk/souffle.git
cd souffle/app
flutter pub get
open ios/Runner.xcworkspace     # set your signing team, then Product > Archive
flutter build macos             # or open macos/Runner.xcworkspace
```

Signing is the only thing that must be done on the Mac — Xcode needs an
Apple Developer team selected under Runner > Signing & Capabilities.
