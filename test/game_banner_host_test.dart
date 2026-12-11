// The app and its tests still import Material through this library.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/app.dart';
import 'package:ludo_game/core/constants.dart';
import 'package:ludo_game/screens/widgets/game_banner_host.dart';

void main() {
  testWidgets('content sits above the banner and the home indicator', (
    tester,
  ) async {
    const bannerKey = Key('ad-banner');
    const screenKey = Key('screen');
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: GameBannerHost(
          banner: SizedBox(key: bannerKey, width: double.infinity, height: 50),
          child: _PaddingProbe(screenKey: screenKey),
        ),
      ),
    );

    final banner = tester.getRect(find.byKey(bannerKey));
    final screen = tester.getRect(find.byKey(screenKey));
    expect(screen.bottom, lessThanOrEqualTo(banner.top));
    expect(banner.bottom, closeTo(800 - 34, 0.1));
    expect(banner.top, closeTo(800 - 34 - 50, 0.1));
    expect(find.text('bottom-pad:0'), findsOneWidget);
  });

  testWidgets('the keyboard hides the banner without unloading it', (
    tester,
  ) async {
    const bannerKey = Key('ad-banner');
    const screenKey = Key('screen');
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: GameBannerHost(
          banner: SizedBox(key: bannerKey, width: double.infinity, height: 50),
          child: SizedBox.expand(key: screenKey),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(screenKey)).height, 750);

    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pump();

    final offstage = find.descendant(
      of: find.byType(GameBannerHost),
      matching: find.byType(Offstage),
    );
    expect(tester.getSize(offstage).height, 0);
    expect(find.byKey(bannerKey, skipOffstage: false), findsOneWidget);
    expect(tester.getSize(find.byKey(screenKey)).height, 800);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    expect(tester.getSize(find.byKey(screenKey)).height, 750);
  });

  testWidgets('the banner host wraps every route', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: LudoApp()));
    expect(find.byType(GameBannerHost), findsOneWidget);

    await tester.pump(TimingConstants.splashHold);
    await tester.pumpAndSettle();

    expect(find.text('PLAY ON THIS DEVICE'), findsOneWidget);
    expect(find.byType(GameBannerHost), findsOneWidget);

    await tester.tap(find.text('SETTINGS'));
    await tester.pumpAndSettle();

    expect(find.text('Player name'), findsOneWidget);
    expect(find.byType(GameBannerHost), findsOneWidget);
  });
}

class _PaddingProbe extends StatelessWidget {
  const _PaddingProbe({required this.screenKey});

  final Key screenKey;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SizedBox.expand(
      key: screenKey,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Text('bottom-pad:${bottom.toStringAsFixed(0)}'),
      ),
    );
  }
}
