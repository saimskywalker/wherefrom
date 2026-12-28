/// Flutter install attribution and deferred deep links.
///
/// Reads the Google Play Install Referrer on Android and, only when the app
/// asks with `appleAdsToken: true`, the Apple AdServices attribution token on
/// iOS. Returns one typed [InstallAttributionResult]: [Attributed],
/// [AppleAdsToken], [Organic] or [Unavailable] — never an exception.
///
/// ```dart
/// import 'package:wherefrom/wherefrom.dart';
///
/// final result = await InstallAttribution.read();
/// if (result case Attributed(:final referrer?)) {
///   final link = referrer.deepLink(allow: ['/items/']);
/// }
/// ```
library;

export 'src/api/install_attribution.dart';
export 'src/model/install_facts.dart';
export 'src/model/install_referrer.dart';
export 'src/model/install_source.dart';
export 'src/model/play_store_url.dart';
export 'src/model/result.dart';
export 'src/platform/method_channel.dart' show MethodChannelInstallAttribution;
export 'src/platform/platform_interface.dart';
