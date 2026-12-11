import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/debug_log.dart';
import 'banner_ad_policy.dart';

/// Starts the Mobile Ads SDK at process startup.
///
/// A consent check is attempted first. If UMP is missing, the update fails,
/// or the call never returns, ads are still initialized.
class AdsBootstrap {
  AdsBootstrap({
    required this.supported,
    required Future<void> Function() requestConsent,
    required Future<void> Function() initializeSdk,
    this.consentTimeout = const Duration(seconds: 90),
  }) : _requestConsent = requestConsent,
       _initializeSdk = initializeSdk;

  final bool supported;

  /// How long a consent call may hang before ads start anyway.
  ///
  /// A form the player is reading normally finishes well inside this window.
  /// The cap exists so a missing or stuck UMP callback cannot block ads.
  final Duration consentTimeout;

  final Future<void> Function() _requestConsent;
  final Future<void> Function() _initializeSdk;

  Future<void>? _inFlight;
  var _sdkReady = false;

  /// Requests consent (best effort), then initializes the SDK.
  ///
  /// Concurrent callers share one in-flight attempt. A failed SDK init is
  /// retried on the next call. Consent is attempted again with that retry;
  /// a consent failure in the same attempt still falls through to init.
  Future<void> prepare() {
    if (!supported) return Future<void>.value();
    final current = _inFlight;
    if (current != null) return current;
    final run = _run();
    _inFlight = run;
    return run.whenComplete(() {
      if (!_sdkReady && identical(_inFlight, run)) {
        _inFlight = null;
      }
    });
  }

  Future<void> _run() async {
    try {
      await _requestConsent().timeout(consentTimeout);
    } catch (error) {
      debugLog('ump consent skipped', {'error': error.toString()});
    }
    if (_sdkReady) return;
    try {
      await _initializeSdk();
      _sdkReady = true;
    } catch (error) {
      debugLog('mobile ads init failed', {'error': error.toString()});
    }
  }
}

/// Production bootstrap used by [main] and the banner.
final AdsBootstrap adsBootstrap = AdsBootstrap(
  supported: BannerAdPolicy.mobileAdsSupported,
  requestConsent: requestUmpConsent,
  initializeSdk: () async {
    await MobileAds.instance.initialize();
  },
);

/// Asks UMP for consent, then returns whether or not a form was shown.
///
/// Errors are logged and swallowed. Callers still initialize ads.
Future<void> requestUmpConsent() async {
  final updated = Completer<void>();
  try {
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        if (!updated.isCompleted) updated.complete();
      },
      (FormError error) {
        debugLog('ump consent update failed', {
          'code': error.errorCode,
          'message': error.message,
        });
        if (!updated.isCompleted) updated.complete();
      },
    );
  } catch (error) {
    debugLog('ump consent update threw', {'error': error.toString()});
    return;
  }
  await updated.future;

  try {
    await ConsentForm.loadAndShowConsentFormIfRequired((FormError? error) {
      if (error == null) return;
      debugLog('ump consent form failed', {
        'code': error.errorCode,
        'message': error.message,
      });
    });
  } catch (error) {
    debugLog('ump consent form threw', {'error': error.toString()});
  }
}
