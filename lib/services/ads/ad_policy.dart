import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Ad unit selection and retry timing.
///
/// Release builds request the production units. Debug and profile builds
/// (`kReleaseMode` is false for both) request Google's demo units, so local
/// testing never counts as invalid traffic.
abstract final class AdPolicy {
  /// AdMob application id for `com.the_lazy_bear_club.ludo_game`.
  ///
  /// Registered in the Android manifest. The iOS plist uses the same value
  /// until an iOS app is created in AdMob.
  static const appId = 'ca-app-pub-8661918790125012~8415155876';

  /// Production banner unit from the owner's AdMob account.
  static const releaseBannerUnitId = 'ca-app-pub-8661918790125012/6926814384';

  /// Google's demo unit for anchored adaptive banners on Android.
  static const androidAnchoredTestUnitId =
      'ca-app-pub-3940256099942544/9214589741';

  /// Google's demo unit for anchored adaptive banners on iOS.
  static const iosAnchoredTestUnitId = 'ca-app-pub-3940256099942544/2435281174';

  /// Production interstitial unit from the owner's AdMob account.
  static const releaseInterstitialUnitId =
      'ca-app-pub-8661918790125012/3051982706';

  /// Google's demo interstitial on Android.
  static const androidInterstitialTestUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  /// Google's demo interstitial on iOS.
  static const iosInterstitialTestUnitId =
      'ca-app-pub-3940256099942544/4411468910';

  /// Tallest banner allowed, in logical pixels.
  ///
  /// Close to a standard 50-pt phone banner, so the board keeps its room.
  static const bannerMaxHeight = 60;

  static const retryInitial = Duration(seconds: 2);
  static const retryMax = Duration(seconds: 60);

  /// Mobile Ads ships for Android and iOS devices only.
  ///
  /// Widget tests set [defaultTargetPlatform] to Android, but they run on the
  /// host and must not start the native SDK (a hung consent call leaves a
  /// timer that fails the test).
  static bool get mobileAdsSupported {
    if (kIsWeb) return false;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  /// Banner unit for this build.
  ///
  /// [releaseMode] defaults to [kReleaseMode]. Non-iOS test builds use the
  /// Android demo unit.
  static String bannerUnitId({bool? releaseMode, TargetPlatform? platform}) {
    final release = releaseMode ?? kReleaseMode;
    if (release) return releaseBannerUnitId;
    final target = platform ?? defaultTargetPlatform;
    if (target == TargetPlatform.iOS) return iosAnchoredTestUnitId;
    return androidAnchoredTestUnitId;
  }

  /// Interstitial unit for this build.
  ///
  /// Same [kReleaseMode] split as [bannerUnitId]. Non-iOS test builds use
  /// the Android demo unit.
  static String interstitialUnitId({
    bool? releaseMode,
    TargetPlatform? platform,
  }) {
    final release = releaseMode ?? kReleaseMode;
    if (release) return releaseInterstitialUnitId;
    final target = platform ?? defaultTargetPlatform;
    if (target == TargetPlatform.iOS) return iosInterstitialTestUnitId;
    return androidInterstitialTestUnitId;
  }

  /// Delay before trying again after the [failureCount]-th failed load.
  ///
  /// The first failure waits [retryInitial]. Each further failure doubles
  /// the wait, capped at [retryMax].
  static Duration retryDelay(int failureCount) {
    if (failureCount <= 1) return retryInitial;
    final steps = failureCount - 1;
    final cappedSteps = steps > 5 ? 5 : steps;
    final seconds = retryInitial.inSeconds << cappedSteps;
    if (seconds > retryMax.inSeconds) return retryMax;
    return Duration(seconds: seconds);
  }
}
