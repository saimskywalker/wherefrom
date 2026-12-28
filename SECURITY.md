# Security policy

## Supported versions

Fixes land on the latest minor release of each package in this repository.

| Package | Supported |
|---|---|
| `wherefrom` | 0.5.x |
| `wherefrom_builder` | 0.2.x |

Older versions do not get backports. Upgrade to the latest release first.

## What the packages read, write and send

`wherefrom` (the Flutter plugin):

- **Android.** It asks the Play Store's Install Referrer service for the
  referrer (through the `installreferrer` library, which adds the
  `BIND_GET_INSTALL_REFERRER_SERVICE` permission), and `PackageManager` for
  the installer package, the install and update times and the version name.
  It writes up to three small files in `noBackupFilesDir`, which Android
  backups skip: `imaji_install_attribution.first_seen`, `.handled` and
  `.failed_reads`. They hold a timestamp or a count, nothing else.
- **iOS.** By default it reads nothing and does not call AdServices. Only
  with `appleAdsToken: true` does a read on a device call
  `AAAttribution.attributionToken()`. Apple's framework may contact Apple to
  issue the token (a failure is `UnavailableReason.networkError`); the
  plugin itself opens no connection. It writes two small files in
  Application Support, excluded from backups: the handled marker and the
  failed-read count.
- **Sends nothing.** The plugin's own code (Dart, Kotlin and Swift) makes
  no network request, has no analytics and logs nothing. The Dart side reads no files and opens no
  connection; `packages/wherefrom/test/architecture_test.dart` fails if
  code that does is added. What the app does with the referrer or the token
  is up to the app.
- **Logs.** `Attributed.toString()` includes the raw referrer, which can
  carry campaign values or click IDs; the iOS token is shown only as its
  length. `DeepLinkRejected.value` is text anyone can put in a store link.

`wherefrom_builder` is pure Dart: it reads no files, opens no connection
and has no runtime dependencies (`test/purity_test.dart` and CI check
this).

## Reporting a vulnerability

Please report privately: open this repository's **Security** tab and choose
**Report a vulnerability**. This creates a private advisory that only you and
the maintainer can see.

Do **not** open a public issue, pull request or discussion for a
vulnerability.

Useful things to include:

- the package and version, and the platform (Android, iOS, or the Dart
  builder on a server)
- what an attacker controls (for example a crafted referrer or deep link
  string) and what they can achieve
- a minimal reproduction: the input, the call, and the result
- any fix you have in mind

Please replace real install referrers, advertising tokens and user
identifiers with made-up values.

## What to expect

You will usually get a first reply within a week. Once the issue is
confirmed, a fix is prepared in the private advisory, released, and the
advisory is published with credit to you unless you prefer otherwise.
