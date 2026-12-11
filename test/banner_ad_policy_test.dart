import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/services/ads/banner_ad_policy.dart';

void main() {
  test('widget tests do not start the native ads SDK', () {
    expect(Platform.environment.containsKey('FLUTTER_TEST'), isTrue);
    expect(BannerAdPolicy.mobileAdsSupported, isFalse);
  });

  test('release builds use the production banner unit', () {
    expect(
      BannerAdPolicy.bannerUnitId(
        releaseMode: true,
        platform: TargetPlatform.android,
      ),
      BannerAdPolicy.releaseBannerUnitId,
    );
    expect(
      BannerAdPolicy.bannerUnitId(
        releaseMode: true,
        platform: TargetPlatform.iOS,
      ),
      BannerAdPolicy.releaseBannerUnitId,
    );
  });

  test('debug and profile builds use Google anchored adaptive demo units', () {
    expect(
      BannerAdPolicy.bannerUnitId(
        releaseMode: false,
        platform: TargetPlatform.android,
      ),
      BannerAdPolicy.androidAnchoredTestUnitId,
    );
    expect(
      BannerAdPolicy.bannerUnitId(
        releaseMode: false,
        platform: TargetPlatform.iOS,
      ),
      BannerAdPolicy.iosAnchoredTestUnitId,
    );
    expect(
      BannerAdPolicy.androidAnchoredTestUnitId,
      isNot(BannerAdPolicy.releaseBannerUnitId),
    );
  });

  test('banner retries back off and then stay capped', () {
    expect(BannerAdPolicy.retryDelay(1), const Duration(seconds: 2));
    expect(BannerAdPolicy.retryDelay(2), const Duration(seconds: 4));
    expect(BannerAdPolicy.retryDelay(3), const Duration(seconds: 8));
    expect(BannerAdPolicy.retryDelay(4), const Duration(seconds: 16));
    expect(BannerAdPolicy.retryDelay(5), const Duration(seconds: 32));
    expect(BannerAdPolicy.retryDelay(6), const Duration(seconds: 60));
    expect(BannerAdPolicy.retryDelay(12), const Duration(seconds: 60));
  });

  test('android manifest registers the AdMob app id', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('com.google.android.gms.ads.APPLICATION_ID'));
    expect(manifest, contains(BannerAdPolicy.appId));
    expect(
      manifest,
      contains('com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT'),
    );
  });

  test('ios plist carries the shared app id until an iOS app exists', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('GADApplicationIdentifier'));
    expect(plist, contains(BannerAdPolicy.appId));
    expect(plist, contains('GADDelayAppMeasurementInit'));
  });
}
