import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/debug_log.dart';
import 'ad_policy.dart';
import 'ads_bootstrap.dart';

/// End-of-match interstitial.
///
/// [showIfReady] returns immediately when no ad is loaded, so the results
/// screen is never held up. A loaded ad uses the SDK's own close button.
abstract class InterstitialAds {
  /// Starts loading if nothing is already loading, ready, or waiting to retry.
  Future<void> preload();

  /// Shows a preloaded ad and completes when it is dismissed or fails to show.
  ///
  /// Completes immediately when no ad is ready.
  Future<void> showIfReady();
}

/// Used in tests and on platforms without the Mobile Ads SDK.
class NoopInterstitialAds implements InterstitialAds {
  const NoopInterstitialAds();

  @override
  Future<void> preload() async {}

  @override
  Future<void> showIfReady() async {}
}

/// Callbacks for one interstitial load.
class InterstitialLoadHandlers {
  const InterstitialLoadHandlers({
    required this.onLoaded,
    required this.onFailed,
  });

  final void Function(Object ad) onLoaded;
  final void Function(Object error) onFailed;
}

/// Callbacks for one interstitial presentation.
class InterstitialShowHandlers {
  const InterstitialShowHandlers({
    required this.onDismissed,
    required this.onFailedToShow,
  });

  final void Function() onDismissed;
  final void Function(Object error) onFailedToShow;
}

/// Preloads an interstitial and shows it only when one is already loaded.
class InterstitialController implements InterstitialAds {
  InterstitialController({
    required this.supported,
    required Future<void> Function() prepareSdk,
    required Future<void> Function(InterstitialLoadHandlers handlers) load,
    required Future<void> Function(Object ad, InterstitialShowHandlers handlers)
    show,
    required void Function(Object ad) disposeAd,
    Duration Function(int failureCount)? retryDelay,
    void Function(Duration delay, void Function() callback)? schedule,
  }) : _prepareSdk = prepareSdk,
       _load = load,
       _show = show,
       _disposeAd = disposeAd,
       _retryDelay = retryDelay ?? AdPolicy.retryDelay,
       _schedule = schedule ?? _timer;

  final bool supported;

  final Future<void> Function() _prepareSdk;
  final Future<void> Function(InterstitialLoadHandlers handlers) _load;
  final Future<void> Function(Object ad, InterstitialShowHandlers handlers)
  _show;
  final void Function(Object ad) _disposeAd;
  final Duration Function(int failureCount) _retryDelay;
  final void Function(Duration delay, void Function() callback) _schedule;

  Object? _ad;
  var _ready = false;
  var _loading = false;
  var _retryPending = false;
  var _failures = 0;
  var _generation = 0;
  var _retryToken = 0;
  Future<void>? _showInFlight;

  /// Whether a creative is waiting to be shown.
  bool get isReady => _ready;

  @override
  Future<void> preload() {
    if (!supported || _ready || _loading || _retryPending) {
      return Future<void>.value();
    }
    return _startLoad();
  }

  @override
  Future<void> showIfReady() {
    if (!_ready || _ad == null) return Future<void>.value();
    return _showInFlight ??= _present().whenComplete(() {
      _showInFlight = null;
    });
  }

  Future<void> _present() async {
    final ad = _ad;
    if (ad == null) return;
    _ad = null;
    _ready = false;
    final dismissed = Completer<void>();
    var presented = false;
    try {
      await _show(
        ad,
        InterstitialShowHandlers(
          onDismissed: () {
            if (!dismissed.isCompleted) dismissed.complete();
          },
          onFailedToShow: (error) {
            debugLog('interstitial failed to show', {
              'error': error.toString(),
            });
            if (!dismissed.isCompleted) dismissed.complete();
          },
        ),
      ).timeout(const Duration(seconds: 8));
      presented = true;
    } catch (error) {
      debugLog('interstitial show failed', {'error': error.toString()});
      _disposeAd(ad);
    }
    if (presented && !dismissed.isCompleted) {
      await dismissed.future;
    }
    // The next match's ad loads in the background. Waiting for it here would
    // hold the results screen.
    unawaited(preload());
  }

  Future<void> _startLoad() async {
    if (_loading || _ready) return;
    _loading = true;
    _retryPending = false;
    final generation = ++_generation;
    try {
      await _prepareSdk();
    } catch (error) {
      debugLog('interstitial sdk prepare failed', {'error': error.toString()});
    }
    if (generation != _generation) return;

    var handled = false;
    final done = Completer<void>();
    void mark() {
      if (!done.isCompleted) done.complete();
    }

    void fail(Object error) {
      if (handled || generation != _generation) return;
      handled = true;
      _loading = false;
      debugLog('interstitial failed to load', {'error': error.toString()});
      _armRetry();
      mark();
    }

    void succeed(Object ad) {
      if (handled || generation != _generation) {
        _disposeAd(ad);
        mark();
        return;
      }
      handled = true;
      _ad = ad;
      _ready = true;
      _loading = false;
      _failures = 0;
      _retryToken += 1;
      _retryPending = false;
      mark();
    }

    try {
      await _load(InterstitialLoadHandlers(onLoaded: succeed, onFailed: fail));
      await done.future.timeout(const Duration(seconds: 30));
    } catch (error) {
      fail(error);
    }
  }

  void _armRetry() {
    _failures += 1;
    _retryPending = true;
    final token = ++_retryToken;
    final delay = _retryDelay(_failures);
    debugLog('interstitial retry scheduled', {
      'attempt': _failures,
      'retryInMs': delay.inMilliseconds,
    });
    _schedule(delay, () {
      if (token != _retryToken) return;
      _retryPending = false;
      unawaited(_startLoad());
    });
  }

  static void _timer(Duration delay, void Function() callback) {
    Timer(delay, callback);
  }
}

/// Production interstitial. No-ops in widget tests and on desktop.
final InterstitialAds interstitialAds = InterstitialController(
  supported: AdPolicy.mobileAdsSupported,
  prepareSdk: adsBootstrap.prepare,
  load: _loadInterstitial,
  show: _showInterstitial,
  disposeAd: _disposeInterstitial,
);

final interstitialAdsProvider = Provider<InterstitialAds>(
  (ref) => interstitialAds,
);

Future<void> _loadInterstitial(InterstitialLoadHandlers handlers) {
  return InterstitialAd.load(
    adUnitId: AdPolicy.interstitialUnitId(),
    request: const AdRequest(),
    adLoadCallback: InterstitialAdLoadCallback(
      onAdLoaded: handlers.onLoaded,
      onAdFailedToLoad: handlers.onFailed,
    ),
  );
}

Future<void> _showInterstitial(
  Object ad,
  InterstitialShowHandlers handlers,
) async {
  final interstitial = ad as InterstitialAd;
  interstitial.fullScreenContentCallback = FullScreenContentCallback(
    onAdDismissedFullScreenContent: (ad) {
      unawaited(ad.dispose());
      handlers.onDismissed();
    },
    onAdFailedToShowFullScreenContent: (ad, error) {
      debugLog('interstitial failed to show', {
        'code': error.code,
        'message': error.message,
      });
      unawaited(ad.dispose());
      handlers.onFailedToShow(error);
    },
  );
  await interstitial.show();
}

void _disposeInterstitial(Object ad) {
  if (ad is! InterstitialAd) return;
  unawaited(ad.dispose());
}
