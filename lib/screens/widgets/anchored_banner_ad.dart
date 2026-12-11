import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/debug_log.dart';
import '../../services/ads/ads_bootstrap.dart';
import '../../services/ads/ad_policy.dart';

/// Full-width adaptive banner, at most [AdPolicy.bannerMaxHeight] tall.
///
/// The slot keeps its height while a creative loads or a retry is pending,
/// so the game layout does not jump and the ad never draws on top of it.
/// A failed load is retried with exponential backoff until one succeeds.
class AnchoredBannerAd extends StatefulWidget {
  const AnchoredBannerAd({super.key});

  @override
  State<AnchoredBannerAd> createState() => _AnchoredBannerAdState();
}

class _AnchoredBannerAdState extends State<AnchoredBannerAd> {
  static const _placeholder = Color(0xFF0A2566);

  BannerAd? _banner;
  AdSize? _reservedSize;
  Timer? _retryTimer;
  int _width = 0;
  int _requestId = 0;
  int _failures = 0;
  var _loaded = false;
  var _retryArmed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width <= 0 || width == _width) return;
    _width = width;
    _failures = 0;
    _reservedSize = AdSize(width: width, height: _reservedSize?.height ?? 50);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _width != width) return;
      unawaited(_load());
    });
  }

  @override
  void dispose() {
    _requestId += 1;
    _retryTimer?.cancel();
    final banner = _banner;
    _banner = null;
    if (banner != null) unawaited(banner.dispose());
    super.dispose();
  }

  Future<void> _load() async {
    final width = _width;
    if (width <= 0) return;

    _retryTimer?.cancel();
    _retryArmed = false;
    final requestId = ++_requestId;

    final previous = _banner;
    _banner = null;
    _loaded = false;
    if (mounted) setState(() {});
    if (previous != null) {
      // Let the current frame drop [AdWidget] before the platform ad is freed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(previous.dispose());
      });
    }
    if (!mounted || requestId != _requestId) return;

    await adsBootstrap.prepare();
    if (!mounted || requestId != _requestId) return;

    // Full width, but capped in height: the large anchored size took about
    // 15% of a phone screen and crowded the board. The real height is only
    // known after load (see [_onLoaded]).
    final size = AdSize.getInlineAdaptiveBannerAdSize(
      width,
      AdPolicy.bannerMaxHeight,
    );

    late final BannerAd banner;
    banner = BannerAd(
      adUnitId: AdPolicy.bannerUnitId(),
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          unawaited(_onLoaded(requestId, banner));
        },
        onAdFailedToLoad: (_, error) {
          debugLog('banner failed to load', {
            'code': error.code,
            'domain': error.domain,
            'message': error.message,
          });
          unawaited(_onFailed(requestId, banner));
        },
      ),
    );

    // The inline size reports height 0 until it loads, so keep the slot's
    // current height reserved meanwhile.
    _banner = banner;
    if (mounted) setState(() {});

    try {
      await banner.load();
    } catch (error) {
      debugLog('banner load threw', {'error': error.toString()});
      await _onFailed(requestId, banner);
    }
  }

  Future<void> _onLoaded(int requestId, BannerAd banner) async {
    if (!mounted || requestId != _requestId || !identical(_banner, banner)) {
      await banner.dispose();
      return;
    }
    var size = _reservedSize ?? AdSize(width: _width, height: 50);
    try {
      final platformSize = await banner.getPlatformAdSize();
      if (platformSize != null && platformSize.height > 0) {
        size = platformSize;
      }
    } catch (error) {
      debugLog('banner platform size failed', {'error': error.toString()});
    }
    if (!mounted || requestId != _requestId || !identical(_banner, banner)) {
      await banner.dispose();
      return;
    }
    setState(() {
      _loaded = true;
      _failures = 0;
      _reservedSize = size;
    });
  }

  Future<void> _onFailed(int requestId, BannerAd banner) async {
    if (requestId != _requestId) {
      await banner.dispose();
      return;
    }
    if (_retryArmed) {
      await banner.dispose();
      return;
    }
    _retryArmed = true;
    if (identical(_banner, banner)) {
      _banner = null;
      _loaded = false;
      if (mounted) setState(() {});
    }
    try {
      await banner.dispose();
    } catch (error) {
      debugLog('banner dispose failed', {'error': error.toString()});
    }
    if (!mounted || requestId != _requestId) return;

    _failures += 1;
    final delay = AdPolicy.retryDelay(_failures);
    debugLog('banner retry scheduled', {
      'attempt': _failures,
      'retryInMs': delay.inMilliseconds,
    });
    _retryTimer = Timer(delay, () {
      if (!mounted || requestId != _requestId) return;
      unawaited(_load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final reserved = _reservedSize;
    if (reserved == null || reserved.height <= 0) {
      return const SizedBox.shrink();
    }
    final banner = _loaded ? _banner : null;
    return ColoredBox(
      color: _placeholder,
      child: SizedBox(
        width: double.infinity,
        height: reserved.height.toDouble(),
        child: banner == null
            ? null
            : Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: reserved.width.toDouble(),
                  height: reserved.height.toDouble(),
                  child: AdWidget(
                    key: ValueKey<int>(identityHashCode(banner)),
                    ad: banner,
                  ),
                ),
              ),
      ),
    );
  }
}
