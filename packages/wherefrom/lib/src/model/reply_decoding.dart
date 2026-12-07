// Turns the plain maps the native sides send over the method channel into
// typed values. Pure: no channel, no I/O, so every rule here is testable
// with a literal map. None of these functions throws.
import 'install_facts.dart';
import 'install_referrer.dart';
import 'install_source.dart';
import 'result.dart';

/// Turns the native `read` reply into a result. Never throws.
InstallAttributionResult decodeReadReply(
  Object? reply, {
  InstallSource? installSource,
}) {
  if (reply is! Map) {
    return Unavailable(
      UnavailableReason.internalError,
      message: 'Unexpected reply: ${reply.runtimeType}',
      installSource: installSource,
    );
  }
  switch (reply['status']) {
    case 'referrer':
      final raw = reply['referrer'];
      if (raw is! String?) {
        return Unavailable(
          UnavailableReason.internalError,
          message: 'Unexpected referrer: ${raw.runtimeType}',
          installSource: installSource,
        );
      }
      return classifyReferrer(
        raw,
        clickedAt: _seconds(reply['clickSeconds']),
        installBeganAt: _seconds(reply['installBeginSeconds']),
        clickedAtServer: _seconds(reply['clickServerSeconds']),
        installBeganAtServer: _seconds(reply['installBeginServerSeconds']),
        versionAtInstall: _string(reply['versionAtInstall']),
        installSource: installSource,
      );
    case 'token':
      final token = reply['token'];
      if (token is String && token.isNotEmpty) {
        return Attributed(
          source: AttributionSource.appleAds,
          token: token,
          installSource: installSource,
        );
      }
      return Unavailable(
        UnavailableReason.internalError,
        message: 'Empty attribution token.',
        installSource: installSource,
      );
    case 'unavailable':
      return Unavailable(
        UnavailableReason.parse(reply['reason']),
        message: _string(reply['message']),
        installSource: installSource,
      );
    default:
      return Unavailable(
        UnavailableReason.internalError,
        message: 'Unknown status: ${reply['status']}',
        installSource: installSource,
      );
  }
}

/// Decides [Attributed] vs [Organic] for a Play referrer string. See
/// [InstallReferrer.isOrganic] for the rule.
InstallAttributionResult classifyReferrer(
  String? raw, {
  DateTime? clickedAt,
  DateTime? installBeganAt,
  DateTime? clickedAtServer,
  DateTime? installBeganAtServer,
  String? versionAtInstall,
  InstallSource? installSource,
}) {
  final referrer = InstallReferrer(raw ?? '');
  if (referrer.isOrganic) {
    return Organic(
      referrer: raw == null ? null : referrer,
      installBeganAt: installBeganAt,
      installSource: installSource,
    );
  }
  return Attributed(
    source: AttributionSource.googlePlay,
    referrer: referrer,
    clickedAt: clickedAt,
    installBeganAt: installBeganAt,
    clickedAtServer: clickedAtServer,
    installBeganAtServer: installBeganAtServer,
    versionAtInstall: versionAtInstall,
    installSource: installSource,
  );
}

/// Decodes the native `installSource` reply.
InstallSource? decodeInstallSource(Object? reply) {
  if (reply is! Map) return null;
  if (reply['error'] != null) return null;
  final installer = reply['installerPackage'];
  final initiating = reply['initiatingPackage'];
  // A malformed reply is "unknown", never a guess such as `sideload`.
  if (installer is! String? || initiating is! String?) return null;
  return InstallSource.fromPackages(
    installerPackage: installer,
    initiatingPackage: initiating,
  );
}

/// Decodes the native `installFacts` reply.
InstallFacts? decodeInstallFacts(Object? reply) {
  if (reply is! Map) return null;
  return InstallFacts(
    firstInstalledAt: _millis(reply['firstInstallMs']),
    lastUpdatedAt: _millis(reply['lastUpdateMs']),
    pluginFirstSeenAt: _millis(reply['pluginFirstSeenMs']),
    appVersion: _string(reply['versionName']),
  );
}

String? _string(Object? value) => value is String ? value : null;

/// The largest value `DateTime` accepts, in milliseconds either side of the
/// epoch.
const int _maxMillis = 8640000000000000;

/// Platform reports use 0 for "unknown"; that becomes `null`, not 1970. So
/// does a value no `DateTime` can hold.
DateTime? _millis(Object? value) {
  if (value is! num || !value.isFinite || value <= 0) return null;
  if (value > _maxMillis) return null;
  return DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true);
}

/// [_millis] for a count of seconds. The range is checked before the
/// multiplication, which could overflow an `int`.
DateTime? _seconds(Object? value) {
  if (value is! num || !value.isFinite || value <= 0) return null;
  if (value > _maxMillis ~/ 1000) return null;
  return DateTime.fromMillisecondsSinceEpoch(
    (value * 1000).toInt(),
    isUtc: true,
  );
}
