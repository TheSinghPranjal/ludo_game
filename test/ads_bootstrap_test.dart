import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/services/ads/ads_bootstrap.dart';

void main() {
  test('a failed consent check still initializes ads', () async {
    var initialized = false;
    var consentCalls = 0;
    final bootstrap = AdsBootstrap(
      supported: true,
      requestConsent: () async {
        consentCalls += 1;
        throw StateError('ump missing');
      },
      initializeSdk: () async {
        initialized = true;
      },
    );

    await bootstrap.prepare();

    expect(initialized, isTrue);
    expect(consentCalls, 1);
  });

  testWidgets('a hung consent check still initializes ads', (tester) async {
    var initialized = false;
    final bootstrap = AdsBootstrap(
      supported: true,
      consentTimeout: const Duration(seconds: 5),
      requestConsent: () => Completer<void>().future,
      initializeSdk: () async {
        initialized = true;
      },
    );

    final pending = bootstrap.prepare();
    await tester.pump(const Duration(seconds: 6));
    await pending;

    expect(initialized, isTrue);
  });

  test('unsupported platforms never touch consent or the SDK', () async {
    var called = false;
    final bootstrap = AdsBootstrap(
      supported: false,
      requestConsent: () async {
        called = true;
      },
      initializeSdk: () async {
        called = true;
      },
    );

    await bootstrap.prepare();

    expect(called, isFalse);
  });

  test('a successful init is not repeated', () async {
    var count = 0;
    final bootstrap = AdsBootstrap(
      supported: true,
      requestConsent: () async {},
      initializeSdk: () async {
        count += 1;
      },
    );

    await bootstrap.prepare();
    await bootstrap.prepare();

    expect(count, 1);
  });

  test('a failed init is retried on the next prepare', () async {
    var count = 0;
    final bootstrap = AdsBootstrap(
      supported: true,
      requestConsent: () async {},
      initializeSdk: () async {
        count += 1;
        if (count == 1) throw StateError('init failed');
      },
    );

    await bootstrap.prepare();
    await bootstrap.prepare();

    expect(count, 2);
  });
}
