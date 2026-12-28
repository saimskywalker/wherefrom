# Setup

## Requirements

Flutter 3.44+ / Dart 3.12+. Android minSdk 21. iOS 15 (Flutter's own
minimum). Swift Package Manager and CocoaPods are both supported.

There is nothing to configure: no manifest edits, no `Info.plist` keys, no
App Tracking Transparency prompt.

## Install

```bash
flutter pub add wherefrom
```

or add it to `pubspec.yaml` yourself:

```yaml
dependencies:
  wherefrom: ^0.5.0
```

## Tracking `main`

To try unreleased changes before they reach pub.dev, depend on the
repository's `main` branch instead. It is not a release: pin a commit with
`ref:` if you need a reproducible build.

```yaml
dependencies:
  wherefrom:
    git:
      url: https://github.com/saimskywalker/wherefrom.git
      path: packages/wherefrom
      ref: main
```

## Android build setup

Nothing to configure. The plugin's `android/build.gradle.kts` applies only
`com.android.library` and configures Kotlin through the top-level
`kotlin { compilerOptions { jvmTarget } }` block, exactly as Flutter's
[built-in Kotlin guide for plugin authors](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors)
prescribes. There is no Kotlin Gradle Plugin line in any build file, so
Flutter's *"Your app uses the following plugins that apply Kotlin Gradle
Plugin (KGP)"* warning never names this plugin. Flutter's check is a text
match on the plugin's build file, and there is nothing to match.

| Host app | Works? |
|---|---|
| AGP 9.x, `android.builtInKotlin=true` (Flutter 3.47+) | Yes. Verified with the example app; no KGP warning. |
| AGP 9.x, `android.builtInKotlin=false` (Flutter 3.44+) | Yes, verified. Flutter's Gradle plugin applies `kotlin-android` to plugins that do not declare it. |
| AGP 8.x | Yes, as long as the app has KGP 2.0+ on its classpath (every Flutter 3.44+ template does). |

With built-in Kotlin, AGP compiles Kotlin with the KGP version on the build
classpath, and Flutter refuses versions that are too old. Flutter 3.50 needs
AGP 9.1.1+ and KGP 2.4.10+, and warns below AGP 9.3.1, KGP 2.4.20 and Gradle
9.5.0. Keep a line such as `id("org.jetbrains.kotlin.android") version
"2.4.20" apply false` in the app's `settings.gradle.kts`. It is a version
pin, applied to no module, and Flutter does not warn about it.

## Release builds

CI builds the example the way a store receives it, on every push
([workflow](https://github.com/saimskywalker/wherefrom/actions/workflows/ci.yml)):

- **R8.** A release app bundle, shrunk by R8 in full mode (AGP's default),
  is installed on an emulator and must get a typed result from `read()`.
  The plugin needs no keep rules in your app.
- **Merged manifest.** The plugin adds one `<queries>` entry, and the
  Install Referrer library one permission, to your app's manifest.
  [`merged-manifest.snapshot.xml`](merged-manifest.snapshot.xml) is the exact
  list; CI fails if a release build adds anything else.
- **16 KB pages.** The plugin ships no native code, so it cannot break
  Android's 16 KB page size requirement. CI checks that every `.so` in the
  bundle is 16 KB aligned.
- **iOS.** Release builds for devices with Swift Package Manager (the
  example) and with CocoaPods (a new app with Swift Package Manager turned
  off). Both must contain the plugin's `PrivacyInfo.xcprivacy`.

## AdServices is linked, not called

Without `appleAdsToken: true` the plugin never calls AdServices, but the
framework is still linked: `otool -L` on a release build of your app lists
`AdServices.framework`, whether or not you opt in. There is no build setting
to leave it out.

Weak linking was tried and not adopted, because it does not remove that
entry. Release device builds, Xcode 27.3, Flutter 3.47.7, December 2026:

| Integration | Change | `otool -L` for AdServices |
|---|---|---|
| SwiftPM | none (`.linkedFramework`) | listed in `Runner` |
| SwiftPM | `.unsafeFlags(["-Xlinker", "-weak_framework", "-Xlinker", "AdServices"])` | listed, marked `weak` |
| CocoaPods | none (`s.frameworks`) | listed in `Runner` and `wherefrom.framework` |
| CocoaPods | `s.weak_frameworks` | listed in both, marked `weak` |

Weak linking lets an app start on a system that lacks the framework.
AdServices exists since iOS 14.3 and the plugin needs iOS 15, so it would
gain nothing here, and `Package.swift` has no weak-linking setting other
than `unsafeFlags`. To check your own build:

```bash
otool -L build/ios/iphoneos/Runner.app/Runner | grep AdServices
```

If your app must not link the framework at all, do not include this plugin
in its iOS build.
