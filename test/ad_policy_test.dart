import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/services/ads/ad_policy.dart';

void main() {
  test('widget tests do not start the native ads SDK', () {
    expect(Platform.environment.containsKey('FLUTTER_TEST'), isTrue);
    expect(AdPolicy.mobileAdsSupported, isFalse);
  });

  test('release builds use the production banner unit', () {
    expect(
      AdPolicy.bannerUnitId(
        releaseMode: true,
        platform: TargetPlatform.android,
      ),
      AdPolicy.releaseBannerUnitId,
    );
    expect(
      AdPolicy.bannerUnitId(releaseMode: true, platform: TargetPlatform.iOS),
      AdPolicy.releaseBannerUnitId,
    );
  });

  test('debug and profile builds use Google anchored adaptive demo units', () {
    expect(
      AdPolicy.bannerUnitId(
        releaseMode: false,
        platform: TargetPlatform.android,
      ),
      AdPolicy.androidAnchoredTestUnitId,
    );
    expect(
      AdPolicy.bannerUnitId(releaseMode: false, platform: TargetPlatform.iOS),
      AdPolicy.iosAnchoredTestUnitId,
    );
    expect(
      AdPolicy.androidAnchoredTestUnitId,
      isNot(AdPolicy.releaseBannerUnitId),
    );
  });

  test('release builds use the production interstitial unit', () {
    expect(
      AdPolicy.interstitialUnitId(
        releaseMode: true,
        platform: TargetPlatform.android,
      ),
      AdPolicy.releaseInterstitialUnitId,
    );
    expect(
      AdPolicy.interstitialUnitId(
        releaseMode: true,
        platform: TargetPlatform.iOS,
      ),
      AdPolicy.releaseInterstitialUnitId,
    );
  });

  test('debug and profile builds use Google interstitial demo units', () {
    expect(
      AdPolicy.interstitialUnitId(
        releaseMode: false,
        platform: TargetPlatform.android,
      ),
      AdPolicy.androidInterstitialTestUnitId,
    );
    expect(
      AdPolicy.interstitialUnitId(
        releaseMode: false,
        platform: TargetPlatform.iOS,
      ),
      AdPolicy.iosInterstitialTestUnitId,
    );
    expect(
      AdPolicy.androidInterstitialTestUnitId,
      isNot(AdPolicy.releaseInterstitialUnitId),
    );
  });

  test('banner retries back off and then stay capped', () {
    expect(AdPolicy.retryDelay(1), const Duration(seconds: 2));
    expect(AdPolicy.retryDelay(2), const Duration(seconds: 4));
    expect(AdPolicy.retryDelay(3), const Duration(seconds: 8));
    expect(AdPolicy.retryDelay(4), const Duration(seconds: 16));
    expect(AdPolicy.retryDelay(5), const Duration(seconds: 32));
    expect(AdPolicy.retryDelay(6), const Duration(seconds: 60));
    expect(AdPolicy.retryDelay(12), const Duration(seconds: 60));
  });

  test('android manifest registers the AdMob app id', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('com.google.android.gms.ads.APPLICATION_ID'));
    expect(manifest, contains(AdPolicy.appId));
    expect(
      manifest,
      contains('com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT'),
    );
  });

  test('ios plist carries the shared app id until an iOS app exists', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('GADApplicationIdentifier'));
    expect(plist, contains(AdPolicy.appId));
    expect(plist, contains('GADDelayAppMeasurementInit'));
  });
}
