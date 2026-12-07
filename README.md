# wherefrom

**Install attribution and deferred deep links for Flutter apps, without a
link vendor.**

Two packages that share one set of test vectors: a Flutter plugin that
reads where an install came from on the device, and a pure-Dart builder
that writes the store links on your server.

[![CI](https://github.com/saimskywalker/wherefrom/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/saimskywalker/wherefrom/actions/workflows/ci.yml)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**Status:** maintained. Fixes and maintenance releases continue; new
features are on hold.

| Package | pub.dev | What it is |
|---|---|---|
| [`wherefrom`](packages/wherefrom) | [![pub](https://img.shields.io/pub/v/wherefrom)](https://pub.dev/packages/wherefrom) | Flutter plugin: reads the Play Install Referrer (Android) and the Apple AdServices token (iOS) and turns it into the deep link the user wanted |
| [`wherefrom_builder`](packages/wherefrom_builder) | [![pub](https://img.shields.io/pub/v/wherefrom_builder)](https://pub.dev/packages/wherefrom_builder) | Pure Dart, no dependencies: builds the referrer strings and Play Store URLs on a server |

Start with the plugin's [README](packages/wherefrom/README.md). The parsing
and building rules are pinned by the JSON vectors in
[`packages/wherefrom/test/vectors`](packages/wherefrom/test/vectors), which
both packages' tests read. The packages were called
`imaji_install_attribution` and `imaji_referrer_builder` before 0.3.0 and
0.2.0.

What the plugin reads, stores and sends is in
[SECURITY.md](SECURITY.md#what-the-packages-read-write-and-send). To
contribute, see [Contributing](packages/wherefrom/README.md#contributing) in
the plugin's README and [CONTRIBUTING.md](CONTRIBUTING.md).

[Releasing](RELEASING.md) · [Security](SECURITY.md) ·
[Code of conduct](CODE_OF_CONDUCT.md)

## License

MIT © saimskywalker. See [LICENSE](LICENSE).
