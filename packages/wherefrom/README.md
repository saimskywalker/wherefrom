# wherefrom

**Find out where an install came from, and open the link the user tapped
before they installed.**

A Flutter plugin that reads the Google Play Install Referrer on Android and,
only if you ask for it, the Apple AdServices token on iOS. It returns one
typed result: a campaign, an Apple Ads token, an organic install, or the
reason nothing could be read. It never throws,
needs no manifest edits, `Info.plist` keys or App Tracking Transparency
prompt, and turns a referrer into an in-app path only if that path is on
your allowlist.

[![pub version](https://img.shields.io/pub/v/wherefrom.svg)](https://pub.dev/packages/wherefrom)
[![pub points](https://img.shields.io/pub/points/wherefrom)](https://pub.dev/packages/wherefrom/score)
[![CI](https://github.com/saimskywalker/wherefrom/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/saimskywalker/wherefrom/actions/workflows/ci.yml)
[![Flutter](https://img.shields.io/badge/flutter-%E2%89%A5%203.44-02569B?logo=flutter)](https://docs.flutter.dev/get-started/install)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/LICENSE)

![Android](https://img.shields.io/badge/Android-Play%20Install%20Referrer-3DDC84?logo=android&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-AdServices-black?logo=apple)
![Kotlin Gradle Plugin](https://img.shields.io/badge/Kotlin%20Gradle%20Plugin-not%20applied-lightgrey)

**Status:** maintained. Fixes and maintenance releases continue; new
features are on hold.

[Install](#install) · [What it does](#what-it-does) · [Your data](#your-data) · [Upgrading](#upgrading) · [Contributing](#contributing)

## Install

```bash
flutter pub add wherefrom
```

Needs Flutter 3.44 or newer (Dart 3.12), Android minSdk 21 and iOS 15.
Swift Package Manager and CocoaPods both work. There is nothing to
configure: no manifest edits and no R8 keep rules. The plugin ships no
native libraries, so it cannot break Android's 16 KB page size
requirement. CI builds release
versions for both stores on every push
([setup details](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/setup.md#release-builds)).

```dart
import 'package:wherefrom/wherefrom.dart';

Future<void> routeFromInstall(GoRouter router) async {
  // null once handled, while another startup path holds the claim, after a
  // failed read (retried on the next launch, up to a budget), and on iOS,
  // which has no install referrer.
  final claim = await InstallAttribution.claimOnce();
  if (claim == null) return;
  switch (claim.result) {
    case Attributed(:final referrer?):
      final link = referrer.deepLink(allow: ['/items/', '/profile/']);
      if (link != null) router.go(link.toString());
    case _:
      break; // installed with no campaign
  }
  await claim.complete(); // never again on this install
}
```

Run against the referrer
`utm_source=newsletter&utm_campaign=spring&utm_content=%2Fitems%2F42`:

```text
read(): Attributed(source: googlePlay, referrer: utm_source=newsletter&utm_campaign=spring&utm_content=%2Fitems%2F42, clickedAt: null)
routed: [/items/42]
second launch: claimOnce() -> null (handled)
```

Failures are values, not exceptions: `InstallAttribution.lastSkipReason`
and `lastFailure` say why `claimOnce()` returned `null`. A debug build can
fake a referrer with `InstallAttribution.debugOverride(referrer: ...)`, so
you can test routing without a Play install; the
[testing guide](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/TESTING.md)
shows how to see a real one.

### iOS: opt in to the Apple Ads token

By default nothing is read on iOS: no AdServices call, no token, and the
result is `Unavailable(notRequested)`. If you run Apple Ads campaigns, ask
for the token:

```dart
final claim = await InstallAttribution.claimOnce(appleAdsToken: true);
if (claim == null) return;
switch (claim.result) {
  case Attributed(:final referrer?):
    openLink(referrer); // Android, as above
  case AppleAdsToken(:final token):
    // iOS: your server resolves it with Apple. Not sent? Retry next launch.
    if (!await sendToServer(token)) return claim.release();
  case _:
    break;
}
await claim.complete();
```

A token is not an attribution. Apple issues one for installs with no
campaign too, so the result is `AppleAdsToken`, never `Attributed`; your
server gets the answer from
[Apple's attribution API](https://developer.apple.com/documentation/adservices/aaattribution/attributiontoken()).
The option changes nothing on Android, so one call can serve both platforms.

## What it does

| Feature | Where | What you get |
|---|:---:|---|
| One typed result | ![Android](https://img.shields.io/badge/-Android-3DDC84) ![iOS](https://img.shields.io/badge/-iOS-555555) | `Attributed`, `AppleAdsToken` (iOS, opt-in), `Organic` or `Unavailable(reason)` from a `read()` that never throws |
| No frozen UI | ![Android](https://img.shields.io/badge/-Android-3DDC84) ![iOS](https://img.shields.io/badge/-iOS-555555) | The Play Binder calls and the AdServices call run off the main thread, with a timeout (default 10 s) |
| Typed failures | ![Android](https://img.shields.io/badge/-Android-3DDC84) ![iOS](https://img.shields.io/badge/-iOS-555555) | `DeadObjectException`, `PERMISSION_ERROR`, a null bundle, a missing Play Store, an AdServices network error and more each have their own `UnavailableReason` |
| Consume once | ![Android](https://img.shields.io/badge/-Android-3DDC84) ![iOS](https://img.shields.io/badge/-iOS-555555) | `readOnce()` and `claimOnce()`: first launch only, one claim per process, a retry budget that survives restarts; upgrades from a version without the plugin are skipped on Android |
| Safe deep links | ![Dart](https://img.shields.io/badge/-Dart-0175C2) | `deepLink(allow: [...])` decodes the value exactly once and returns only allowlisted in-app paths; `deepLinkResult()` says why a value was refused |
| Installer detection | ![Android](https://img.shields.io/badge/-Android-3DDC84) | `InstallSource`: Play, Galaxy Store, AppGallery, Amazon, side-load or restore |
| Link building | ![Dart](https://img.shields.io/badge/-Dart-0175C2) | `PlayStoreUrl` here, and [`wherefrom_builder`](https://pub.dev/packages/wherefrom_builder) for pure-Dart servers, both tested against the same JSON vectors |
| Built-in Kotlin | ![Android](https://img.shields.io/badge/-Android-3DDC84) | No Kotlin Gradle Plugin line, so Flutter's KGP warning never names this plugin |

`deepLinkResult(allow: ['/items/'])` on a few referrers, as Play returns
them:

```text
utm_content=%2Fitems%2F42                           -> DeepLinkFound(/items/42)
utm_content=%252Fitems%252F42                       -> DeepLinkRejected(looksDoubleEncoded)
utm_content=%2Fadmin                                -> DeepLinkRejected(notAllowlisted)
utm_content=https%3A%2F%2Fevil.example%2Fitems%2F1  -> DeepLinkRejected(hostNotAllowed)
utm_content=%2F%2Fevil.example                      -> DeepLinkRejected(unsafe)
utm_source=google-play&utm_medium=organic           -> DeepLinkRejected(absent)
```

What the platforms cannot tell you: iOS has no deferred deep link and no
installer package, so `InstallSource` and the upgrade check are Android
only, and the opt-in iOS token says nothing until your server resolves it
with Apple. While developing you will see `Organic`, because Play did not
install your debug build.

The guides go further:
[API](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/api.md) ·
[consume once](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/consume-once.md) ·
[the decoding rule](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/decoding.md) ·
[adopting in an app that already reads the referrer](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/migration.md) ·
[setup](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/setup.md) ·
[testing](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/TESTING.md) ·
[FAQ](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/faq.md) ·
[API reference](https://pub.dev/documentation/wherefrom/latest/)

## Your data

The plugin reads what the platform hands your app about its own install,
and gives it to your code. It does not send it anywhere:

- **No network requests of its own, no analytics, no logging** in its Dart,
  Kotlin or Swift code. On iOS it calls Apple's AdServices only when you
  pass `appleAdsToken: true`; the framework may then contact Apple to issue
  the token (a failure is `UnavailableReason.networkError`).
  A test fails the build if Dart code that reads files or opens a
  connection is added.
- **Adds one `<queries>` entry and one permission to your Android manifest**:
  `com.android.vending`, so it can tell whether the Play Store is
  installed, and the Install Referrer library's
  `BIND_GET_INSTALL_REFERRER_SERVICE`. CI fails a release build that adds
  anything else
  ([snapshot](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/doc/merged-manifest.snapshot.xml)).
  No `INTERNET` permission.
- **Stores a timestamp or a count, nothing else**, in up to three small
  files that backups skip: `noBackupFilesDir` on Android, Application
  Support (excluded from backup) on iOS. They hold the consume-once marker,
  the failed-read count and, on Android, when the plugin first ran.
  `clearHandled()` removes the first two.
- **Declares no tracking and no collected data** in its iOS privacy
  manifest. That covers the plugin, not what your app does with the
  result: if you send the referrer or token to a server, your own store
  answers must say so.
- **Treat the referrer as untrusted input.** Anyone can build a store link
  with any referrer, so route only through `deepLink(allow: ...)`.
  `Attributed.toString()` includes the raw referrer, which can carry
  campaign values or click IDs; the token is printed only as its length.

Report a leak privately, as
[SECURITY.md](https://github.com/saimskywalker/wherefrom/blob/main/SECURITY.md)
describes.

## Upgrading

- **0.4 to 0.5:** on iOS a read no longer fetches the Apple Ads token. Pass
  `appleAdsToken: true` to keep it, and replace `case Attributed(:final
  token?)` with `case AppleAdsToken(:final token)`. Android is unchanged.
- **0.3 to 0.4:** `referrer.utmSource` (and the other UTM getters) became
  `referrer.utm.source`, and `Attributed.installVersion` became
  `versionAtInstall`.
- **From `imaji_install_attribution` (0.2.2 and older):** replace the
  dependency with `wherefrom: ^0.5.0`, the import with
  `package:wherefrom/wherefrom.dart`, and test fakes extend
  `WherefromPlatform`. The stored state keeps its file names, so an
  upgraded app keeps its consume-once state.

Details in the
[CHANGELOG](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/CHANGELOG.md).

## Contributing

The plugin is maintained, not growing: bug fixes, tests, docs and device
reports are welcome; new features wait. A device report ("Play returned X on
<OEM> Android N") helps most, because referrer behaviour varies by vendor
and Play Store version.

[![good first issue](https://img.shields.io/github/issues/saimskywalker/wherefrom/good%20first%20issue?label=good%20first%20issue&color=7057ff)](https://github.com/saimskywalker/wherefrom/issues?q=is%3Aopen+label%3A%22good+first+issue%22+label%3Aaccepted)
[![help wanted](https://img.shields.io/github/issues/saimskywalker/wherefrom/help%20wanted?label=help%20wanted&color=008672)](https://github.com/saimskywalker/wherefrom/issues?q=is%3Aopen+label%3A%22help+wanted%22+label%3Aaccepted)
[![documentation](https://img.shields.io/github/issues/saimskywalker/wherefrom/documentation?label=documentation&color=0075ca)](https://github.com/saimskywalker/wherefrom/issues?q=is%3Aopen+label%3Adocumentation+label%3Aaccepted)
[![bug](https://img.shields.io/github/issues/saimskywalker/wherefrom/bug?label=bug&color=d73a4a)](https://github.com/saimskywalker/wherefrom/issues?q=is%3Aopen+label%3Abug+label%3Aaccepted)

### Pick something

| Label | What it means |
|---|---|
| `good first issue` | Small and self-contained. The issue names the files to touch and has a "Done when" checklist. |
| `help wanted` | Bigger, or needs a Mac, a real device or some Play or Apple background. Ask in the issue if anything is unclear. |
| `documentation` | Docs and FAQ answers. Most need no Dart. |
| `bug` | Something does not work as documented. |
| `accepted` | Ready to work on. Only issues with this label can be closed by a pull request. |

Comment on the issue before you start, so two people do not do the same
work.

### Make the change

```bash
git clone https://github.com/<you>/wherefrom && cd wherefrom/packages/wherefrom
flutter pub get
dart format . && flutter analyze && flutter test   # before a PR
(cd ../wherefrom_builder && dart pub get && dart test)   # if you touched the builder or the vectors
```

### What a pull request needs

The `PR rules` check enforces the first four:

- **`Closes #N`** pointing at an issue labelled `accepted`.
- **A test** for every change to the Dart, Kotlin or Swift sources of
  either package or their examples. A bug fix comes with a test that fails
  without it; a parser fix adds a row to the shared vectors.
- **At most 400 changed lines** (lock files not counted), one issue per
  pull request, and no `// ignore:`, `@Suppress(` or `swiftlint:disable`.
- **At most 2 open pull requests** per person.
- **No real data.** Fixtures use invented names such as `com.example.app`.
- **AI use is fine.** Say which tool and model in the template's "AI use"
  section, write the description yourself, and understand every line you
  submit.

[CONTRIBUTING.md](https://github.com/saimskywalker/wherefrom/blob/main/CONTRIBUTING.md)
has the full checks, including release builds, and
[AGENTS.md](https://github.com/saimskywalker/wherefrom/blob/main/AGENTS.md)
is the brief to give a coding agent.

### What you can expect

A reply on new issues and pull requests within 3 days, and a review within
7 days of the checks going green. If that slips, a comment pinging the
maintainer is welcome. Please follow the
[code of conduct](https://github.com/saimskywalker/wherefrom/blob/main/CODE_OF_CONDUCT.md).

## Trademarks

Google Play and Android are trademarks of Google LLC. Apple, App Store and
iOS are trademarks of Apple Inc. This project is independent and is not
affiliated with, sponsored by or endorsed by Google or Apple.

## License

MIT © saimskywalker. See [LICENSE](https://github.com/saimskywalker/wherefrom/blob/main/packages/wherefrom/LICENSE).
