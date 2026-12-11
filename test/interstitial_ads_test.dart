import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/services/ads/ad_policy.dart';
import 'package:ludo_game/services/ads/interstitial_ads.dart';

void main() {
  test('showIfReady does not block when nothing is loaded', () async {
    var shows = 0;
    final ads = _controller(
      load: (handlers) async {
        handlers.onFailed(StateError('no fill'));
      },
      show: (ad, handlers) async {
        shows += 1;
      },
    );

    await ads.showIfReady();

    expect(shows, 0);
    expect(ads.isReady, isFalse);
  });

  test(
    'a loaded interstitial is shown and then another is preloaded',
    () async {
      final ads = _RecordingAds();
      await ads.controller.preload();
      expect(ads.loads, 1);
      expect(ads.controller.isReady, isTrue);

      final pending = ads.controller.showIfReady();
      expect(ads.shows, 1);
      ads.dismiss();
      await pending;
      await _flush();

      expect(ads.loads, 2);
      expect(ads.controller.isReady, isTrue);
    },
  );

  test('a show failure still returns and preloads the next ad', () async {
    final ads = _RecordingAds(failShow: true);
    await ads.controller.preload();

    await ads.controller.showIfReady();
    await _flush();

    expect(ads.shows, 1);
    expect(ads.loads, 2);
    expect(ads.controller.isReady, isTrue);
  });

  test('a failed load retries with backoff and does not call show', () async {
    Duration? delay;
    void Function()? retry;
    var loads = 0;
    final ads = _controller(
      load: (handlers) async {
        loads += 1;
        if (loads == 1) {
          handlers.onFailed(StateError('no fill'));
        } else {
          handlers.onLoaded(Object());
        }
      },
      schedule: (next, callback) {
        delay = next;
        retry = callback;
      },
    );

    await ads.preload();
    expect(loads, 1);
    expect(ads.isReady, isFalse);
    expect(delay, AdPolicy.retryDelay(1));

    await ads.showIfReady();
    expect(loads, 1);

    retry!.call();
    await _flush();

    expect(loads, 2);
    expect(ads.isReady, isTrue);
  });

  test('unsupported platforms never load or show', () async {
    var calls = 0;
    final ads = _controller(
      supported: false,
      load: (handlers) async {
        calls += 1;
      },
      show: (ad, handlers) async {
        calls += 1;
      },
    );

    await ads.preload();
    await ads.showIfReady();

    expect(calls, 0);
  });
}

Future<void> _flush() async {
  await Future<void>.value();
  await Future<void>.value();
  await Future<void>.value();
}

class _RecordingAds {
  _RecordingAds({this.failShow = false}) {
    controller = _controller(
      load: (handlers) async {
        loads += 1;
        handlers.onLoaded(Object());
      },
      show: (ad, handlers) async {
        shows += 1;
        if (failShow) {
          handlers.onFailedToShow(StateError('not presented'));
          return;
        }
        _dismiss = handlers.onDismissed;
      },
      disposeAd: (ad) {},
    );
  }

  final bool failShow;
  late final InterstitialController controller;
  var loads = 0;
  var shows = 0;
  void Function()? _dismiss;

  void dismiss() => _dismiss!.call();
}

InterstitialController _controller({
  bool supported = true,
  Future<void> Function(InterstitialLoadHandlers handlers)? load,
  Future<void> Function(Object ad, InterstitialShowHandlers handlers)? show,
  void Function(Duration delay, void Function() callback)? schedule,
  void Function(Object ad)? disposeAd,
}) {
  return InterstitialController(
    supported: supported,
    prepareSdk: () async {},
    load: load ?? (handlers) async {},
    show: show ?? (ad, handlers) async {},
    disposeAd: disposeAd ?? (ad) {},
    schedule: schedule ?? (delay, callback) {},
  );
}
