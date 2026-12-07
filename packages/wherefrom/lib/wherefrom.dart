/// Flutter install attribution and deferred deep links.
///
/// Reads the Google Play Install Referrer on Android and the Apple
/// AdServices attribution token on iOS, and returns one typed
/// [InstallAttributionResult]: [Attributed], [Organic] or
/// [Unavailable] — never an exception.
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
