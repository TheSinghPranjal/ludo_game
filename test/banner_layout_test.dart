import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/core/constants.dart';
import 'package:ludo_game/screens/game/game_screen.dart';
import 'package:ludo_game/screens/home/home_screen.dart';
import 'package:ludo_game/screens/result/result_screen.dart';
import 'package:ludo_game/screens/widgets/dice_widget.dart';
import 'package:ludo_game/screens/widgets/game_banner_host.dart';
import 'package:ludo_game/services/ads/ad_policy.dart';
import 'package:ludo_game/state/providers/session_provider.dart';

/// Every screen has to stay usable with the ad banner taking its space.
void main() {
  const bannerKey = Key('ad-banner');

  // Logical size, status bar, navigation bar.
  const phones = {
    'small phone, 3-button nav': (Size(360, 640), 24.0, 48.0),
    'budget phone': (Size(360, 740), 28.0, 48.0),
    'Pixel 9a': (Size(411, 923), 52.0, 24.0),
  };

  Future<ProviderContainer> pumpScreen(
    WidgetTester tester,
    (Size, double, double) phone,
    Widget screen, {
    int players = 0,
  }) async {
    final (size, top, bottom) = phone;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
    tester.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
    addTearDown(tester.view.reset);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    if (players > 0) {
      await container
          .read(sessionProvider.notifier)
          .startPassAndPlay(
            playerCount: players,
            names: [for (var i = 1; i <= players; i++) 'Player $i'],
          );
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(fontFamily: AppFonts.ui),
          builder: (_, child) => GameBannerHost(
            banner: SizedBox(
              key: bannerKey,
              width: double.infinity,
              height: AdPolicy.bannerMaxHeight.toDouble(),
            ),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    return container;
  }

  Future<void> tearDownGame(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    await tester.pumpWidget(const SizedBox());
    await container.read(sessionProvider.notifier).leave();
    await tester.pump(const Duration(seconds: 3));
  }

  for (final MapEntry(key: name, value: phone) in phones.entries) {
    testWidgets('home keeps its artwork: $name', (tester) async {
      await pumpScreen(tester, phone, const HomeScreen());
      final hero = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == 'assets/home/hero.png',
      );
      final slot = tester.getSize(
        find.ancestor(of: hero, matching: find.byType(Center)).first,
      );
      expect(slot.height, greaterThan(130));
    });

    testWidgets('game keeps a playable board: $name', (tester) async {
      final container = await pumpScreen(
        tester,
        phone,
        const GameScreen(),
        players: 4,
      );
      final board = tester.getSize(
        find.byWidgetPredicate((w) => w is GameWidget),
      );
      final dice = tester.getRect(find.byType(DiceWidget));
      final ad = tester.getRect(find.byKey(bannerKey));
      expect(board.width / phone.$1.width, greaterThan(0.92));
      // The ad is the last thing on screen, right above the system bar.
      expect(ad.bottom, phone.$1.height - phone.$3);
      // A missed roll must not land on the ad.
      expect(ad.top - dice.bottom, greaterThanOrEqualTo(8));
      await tearDownGame(tester, container);
    });

    testWidgets('results keep both buttons above the ad: $name', (
      tester,
    ) async {
      final container = await pumpScreen(
        tester,
        phone,
        const ResultScreen(),
        players: 4,
      );
      final ad = tester.getRect(find.byKey(bannerKey));
      expect(tester.getRect(find.text('Play Again')).bottom, lessThan(ad.top));
      expect(tester.getRect(find.text('Exit')).bottom, lessThan(ad.top));
      await tearDownGame(tester, container);
    });
  }
}
