import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wherefrom/wherefrom.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannelInstallAttribution.channel;
  final platform = MethodChannelInstallAttribution();
  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return handler(call);
        });
  }

  setUp(calls.clear);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  group('decodeReadReply', () {
    InstallAttributionResult decode(Object? reply) =>
        MethodChannelInstallAttribution.decodeReadReply(reply);

    test('a campaign referrer is Attributed with timestamps', () {
      final result =
          decode({
                'status': 'referrer',
                'referrer': 'utm_source=newsletter&utm_content=%2Fitems%2F42',
                'clickSeconds': 1700000000,
                'installBeginSeconds': 1700000060,
                'clickServerSeconds': 1700000001,
                'installBeginServerSeconds': 0,
                'versionAtInstall': '1.2.3',
                'instantExperienceLaunched': false,
              })
              as Attributed;
      expect(result.source, AttributionSource.googlePlay);
      expect(result.referrer!.utm.source, 'newsletter');
      expect(
        result.clickedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true),
      );
      expect(result.installBeganAt!.isAfter(result.clickedAt!), isTrue);
      expect(result.clickedAtServer, isNotNull);
      expect(result.installBeganAtServer, isNull, reason: '0 means unknown');
      expect(result.versionAtInstall, '1.2.3');
    });

    test('the default Play referrer is Organic', () {
      final result = decode({
        'status': 'referrer',
        'referrer': 'utm_source=google-play&utm_medium=organic',
        'clickSeconds': 0,
        'installBeginSeconds': 1700000060,
      });
      expect(result, isA<Organic>());
      expect((result as Organic).referrer!.raw, contains('organic'));
      expect(result.installBeganAt, isNotNull);
    });

    test('a null referrer is Organic with no referrer', () {
      final result = decode({'status': 'referrer', 'referrer': null});
      expect((result as Organic).referrer, isNull);
    });

    test('an iOS token is an AppleAdsToken, never Attributed', () {
      final result = decode({'status': 'token', 'token': 'abc'});
      expect(result, isNot(isA<Attributed>()));
      expect((result as AppleAdsToken).token, 'abc');
      expect(result.toString(), isNot(contains('abc')), reason: 'for logs');
    });

    test('an empty token is internalError', () {
      final result = decode({'status': 'token', 'token': ''}) as Unavailable;
      expect(result.reason, UnavailableReason.internalError);
    });

    test('every reason the native sides send is understood', () {
      // Kotlin `Reason` constants and the Swift strings.
      const native = [
        'timeout',
        'playStoreMissing',
        'featureNotSupported',
        'serviceUnavailable',
        'serviceDisconnected',
        'deadService',
        'permissionError',
        'developerError',
        'nullDetails',
        'unknownResponse',
        'internalError',
        'notSupported',
        'notRequested',
        'networkError',
      ];
      for (final name in native) {
        final result =
            decode({'status': 'unavailable', 'reason': name, 'message': 'm'})
                as Unavailable;
        expect(result.reason.name, name);
        expect(result.message, 'm');
      }
      expect(
        native.toSet(),
        UnavailableReason.values.map((r) => r.name).toSet(),
        reason: 'no Dart reason is unreachable',
      );
    });

    test('garbage never throws', () {
      for (final reply in <Object?>[
        null,
        'x',
        42,
        <String, Object?>{},
        {'status': 'wat'},
        {'status': 'unavailable', 'reason': 'fromTheFuture'},
      ]) {
        final result = decode(reply);
        expect(result, isA<Unavailable>(), reason: '$reply');
        expect((result as Unavailable).reason, UnavailableReason.internalError);
      }
    });

    test('a timestamp out of DateTime range is unknown, not a throw', () {
      // DateTime holds at most 8.64e15 ms; Play's longs are not checked.
      for (final seconds in <Object>[
        9007199254740991,
        9223372036854775807, // Long.MAX_VALUE: times 1000 overflows an int
        8640000000001,
        -9007199254740991,
        1e300,
        double.nan,
        double.infinity,
      ]) {
        final result =
            decode({
                  'status': 'referrer',
                  'referrer': 'utm_content=%2Fitems%2F42',
                  'clickSeconds': seconds,
                  'clickServerSeconds': seconds,
                  'installBeginSeconds': seconds,
                  'installBeginServerSeconds': seconds,
                })
                as Attributed;
        expect(result.referrer!.utm.content, '/items/42', reason: '$seconds');
        expect(result.clickedAt, isNull);
        expect(result.clickedAtServer, isNull);
        expect(result.installBeganAt, isNull);
        expect(result.installBeganAtServer, isNull);
      }
    });

    test('a field of the wrong type is ignored, not a throw', () {
      final attributed =
          decode({
                'status': 'referrer',
                'referrer': 'utm_content=%2Fitems%2F42',
                'versionAtInstall': 7,
              })
              as Attributed;
      expect(attributed.versionAtInstall, isNull);

      // Not "no referrer": a referrer of the wrong type is a broken reply.
      expect(
        decode({'status': 'referrer', 'referrer': 42}),
        isA<Unavailable>().having(
          (r) => r.reason,
          'reason',
          UnavailableReason.internalError,
        ),
      );
      expect(
        decode({'status': 'unavailable', 'reason': 'timeout', 'message': 1}),
        isA<Unavailable>()
            .having((r) => r.reason, 'reason', UnavailableReason.timeout)
            .having((r) => r.message, 'message', isNull),
      );
    });
  });

  group('over the channel', () {
    test('read sends the timeout in milliseconds', () async {
      answer(
        (call) => switch (call.method) {
          'read' => {'status': 'referrer', 'referrer': 'gclid=1'},
          _ => null,
        },
      );
      final result = await platform.read(timeout: const Duration(seconds: 4));
      expect(result, isA<Attributed>());
      expect(calls.first.arguments, {'timeoutMs': 4000});
    });

    test('on iOS read does not reach the native side', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((_) => throw StateError('must not be called'));
      final result = await platform.read(timeout: const Duration(seconds: 4));
      expect((result as Unavailable).reason, UnavailableReason.notRequested);
      expect(calls, isEmpty);
    });

    test('readWithAppleAdsToken sends the opt-in', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((_) => {'status': 'token', 'token': 'abc'});
      final result = await platform.readWithAppleAdsToken(
        timeout: const Duration(seconds: 4),
      );
      expect((result as AppleAdsToken).token, 'abc');
      expect(calls.single.method, 'read');
      expect(calls.single.arguments, {
        'timeoutMs': 4000,
        'appleAdsToken': true,
      });
    });

    test('the opt-in changes nothing on Android', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer(
        (call) => switch (call.method) {
          'read' => {'status': 'referrer', 'referrer': 'gclid=1'},
          _ => null,
        },
      );
      final result = await platform.readWithAppleAdsToken(
        timeout: const Duration(seconds: 4),
      );
      expect(result, isA<Attributed>());
    });

    test('on Android the install source rides along', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer(
        (call) => switch (call.method) {
          'read' => {'status': 'unavailable', 'reason': 'playStoreMissing'},
          'installSource' => {
            'installerPackage': 'com.huawei.appmarket',
            'initiatingPackage': null,
            'sdkInt': 31,
          },
          _ => null,
        },
      );
      final result = await platform.read(timeout: const Duration(seconds: 1));
      expect(
        (result as Unavailable).reason,
        UnavailableReason.playStoreMissing,
      );
      expect(result.installSource!.store, InstallStore.huaweiAppGallery);
    });

    test('an install source error becomes null', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer((_) => {'error': 'java.lang.SecurityException'});
      expect(await platform.installSource(), isNull);
    });

    test('a malformed install source is unknown, not a side-load', () {
      expect(
        MethodChannelInstallAttribution.decodeInstallSource({
          'installerPackage': 7,
        }),
        isNull,
      );
      expect(
        MethodChannelInstallAttribution.decodeInstallSource({
          'installerPackage': 'com.android.vending',
          'initiatingPackage': false,
        }),
        isNull,
      );
    });

    test('iOS reports no install source', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((_) => throw StateError('must not be called'));
      expect(await platform.installSource(), isNull);
      expect(calls, isEmpty);
    });

    test('on Android installFacts decodes the native reply', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer(
        (call) => switch (call.method) {
          'installFacts' => {
            'firstInstallMs': 1700000000000,
            'lastUpdateMs': 1700000600000,
            'pluginFirstSeenMs': 1700000700000,
            'versionName': '2.0.0',
          },
          _ => null,
        },
      );
      final facts = (await platform.installFacts())!;
      expect(
        facts.firstInstalledAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true),
      );
      expect(facts.lastUpdatedAt!.isAfter(facts.firstInstalledAt!), isTrue);
      expect(facts.pluginFirstSeenAt!.isAfter(facts.lastUpdatedAt!), isTrue);
      expect(facts.appVersion, '2.0.0');
      expect(facts.predatesPlugin, isTrue);
    });

    test('installFacts: unknown values become null, never a throw', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer(
        (_) => {
          'firstInstallMs': null,
          'lastUpdateMs': 0,
          'pluginFirstSeenMs': 'x',
          'versionName': 7,
        },
      );
      final facts = (await platform.installFacts())!;
      expect(facts.firstInstalledAt, isNull);
      expect(facts.lastUpdatedAt, isNull);
      expect(facts.pluginFirstSeenAt, isNull);
      expect(facts.appVersion, isNull);
      // One value out of DateTime range costs only that value.
      answer(
        (_) => {
          'firstInstallMs': 9007199254740991,
          'lastUpdateMs': 1700000600000,
          'pluginFirstSeenMs': 1e300,
          'versionName': '2.0.0',
        },
      );
      final partial = (await platform.installFacts())!;
      expect(partial.firstInstalledAt, isNull);
      expect(partial.lastUpdatedAt, isNotNull);
      expect(partial.pluginFirstSeenAt, isNull);
      expect(partial.appVersion, '2.0.0');
      answer((_) => 'not a map');
      expect(await platform.installFacts(), isNull);
      answer((_) => throw PlatformException(code: 'io'));
      expect(await platform.installFacts(), isNull);
    });

    test('iOS reports no install facts', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((_) => throw StateError('must not be called'));
      expect(await platform.installFacts(), isNull);
      expect(calls, isEmpty);
    });

    test('no plugin registered is notSupported', () async {
      final result = await platform.read(timeout: const Duration(seconds: 1));
      expect((result as Unavailable).reason, UnavailableReason.notSupported);
    });

    test('a PlatformException is internalError, not a throw', () async {
      answer((_) => throw PlatformException(code: 'X', message: 'nope'));
      final result = await platform.read(timeout: const Duration(seconds: 1));
      expect((result as Unavailable).reason, UnavailableReason.internalError);
      expect(result.message, 'X: nope');
    });

    test('the failed-read count is an int, and anything else throws', () async {
      answer(
        (call) => switch (call.method) {
          'failedReads' => 2,
          'recordFailedRead' => 3,
          _ => null,
        },
      );
      expect(await platform.failedReads(), 2);
      expect(await platform.recordFailedRead(), 3);
      answer((_) => null); // iOS could not store it.
      expect(platform.recordFailedRead(), throwsStateError);
      // The public API turns that into "unknown", not a throw.
      WherefromPlatform.instance = platform;
      expect(await InstallAttribution.failedReads(), isNull);
    });

    test('marker methods map replies and failures to bools', () async {
      answer((call) => call.method == 'isHandled' ? true : null);
      expect(await platform.isHandled(), isTrue);
      expect(await platform.markHandled(), isFalse);
      answer((_) => throw PlatformException(code: 'io'));
      expect(await platform.clearHandled(), isFalse);
    });
  });
}
