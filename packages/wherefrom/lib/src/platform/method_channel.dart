import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../model/install_facts.dart';
import '../model/install_referrer.dart';
import '../model/install_source.dart';
import '../model/reply_decoding.dart' as decoding;
import '../model/result.dart';
import 'platform_interface.dart';

/// The default implementation: talks to the Android and iOS code over a
/// [MethodChannel].
class MethodChannelInstallAttribution extends WherefromPlatform {
  /// The channel shared with the native side.
  @visibleForTesting
  static const MethodChannel channel = MethodChannel(
    'io.github.saimskywalker/wherefrom',
  );

  @override
  Future<InstallAttributionResult> read({required Duration timeout}) async {
    // Answered here, so an app binary built with an older native side makes
    // no AdServices call either.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return const Unavailable(
        UnavailableReason.notRequested,
        message: 'The Apple Ads token was not requested.',
      );
    }
    return _read({'timeoutMs': timeout.inMilliseconds});
  }

  @override
  Future<InstallAttributionResult> readWithAppleAdsToken({
    required Duration timeout,
  }) => _read({'timeoutMs': timeout.inMilliseconds, 'appleAdsToken': true});

  Future<InstallAttributionResult> _read(Map<String, Object> arguments) async {
    final Object? reply;
    try {
      reply = await channel.invokeMethod<Object?>('read', arguments);
    } on MissingPluginException {
      return const Unavailable(
        UnavailableReason.notSupported,
        message: 'No install attribution implementation for this platform.',
      );
    } on PlatformException catch (e) {
      return Unavailable(
        UnavailableReason.internalError,
        message: '${e.code}: ${e.message}',
      );
    }
    final source = await installSource();
    return decodeReadReply(reply, installSource: source);
  }

  @override
  Future<InstallSource?> installSource() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final reply = await channel.invokeMethod<Object?>('installSource');
      return decodeInstallSource(reply);
    } on Object {
      return null;
    }
  }

  @override
  Future<InstallFacts?> installFacts() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return decodeInstallFacts(
        await channel.invokeMethod<Object?>('installFacts'),
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> isHandled() => _bool('isHandled');

  @override
  Future<bool> markHandled() => _bool('markHandled');

  @override
  Future<bool> clearHandled() => _bool('clearHandled');

  @override
  Future<int> failedReads() => _int('failedReads');

  @override
  Future<int> recordFailedRead() => _int('recordFailedRead');

  /// An unusable reply throws, so the caller can tell "unknown" from 0.
  Future<int> _int(String method) async {
    final reply = await channel.invokeMethod<Object?>(method);
    if (reply is int) return reply;
    throw StateError('Unexpected $method reply: ${reply.runtimeType}');
  }

  Future<bool> _bool(String method) async {
    try {
      return await channel.invokeMethod<bool>(method) ?? false;
    } on Object {
      return false;
    }
  }

  /// Turns the native `read` reply into a result. Never throws.
  @visibleForTesting
  static InstallAttributionResult decodeReadReply(
    Object? reply, {
    InstallSource? installSource,
  }) => decoding.decodeReadReply(reply, installSource: installSource);

  /// Decides [Attributed] vs [Organic] for a Play referrer string. See
  /// [InstallReferrer.isOrganic] for the rule.
  static InstallAttributionResult classifyReferrer(
    String? raw, {
    DateTime? clickedAt,
    DateTime? installBeganAt,
    DateTime? clickedAtServer,
    DateTime? installBeganAtServer,
    String? versionAtInstall,
    InstallSource? installSource,
  }) => decoding.classifyReferrer(
    raw,
    clickedAt: clickedAt,
    installBeganAt: installBeganAt,
    clickedAtServer: clickedAtServer,
    installBeganAtServer: installBeganAtServer,
    versionAtInstall: versionAtInstall,
    installSource: installSource,
  );

  /// Decodes the native `installSource` reply.
  @visibleForTesting
  static InstallSource? decodeInstallSource(Object? reply) =>
      decoding.decodeInstallSource(reply);

  /// Decodes the native `installFacts` reply.
  @visibleForTesting
  static InstallFacts? decodeInstallFacts(Object? reply) =>
      decoding.decodeInstallFacts(reply);
}
