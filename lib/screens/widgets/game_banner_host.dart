import 'package:flutter/widgets.dart';

import '../../services/ads/ad_policy.dart';
import 'anchored_banner_ad.dart';

/// Pins a banner under [child] for every route.
///
/// Installed once from [MaterialApp.builder], so new screens inherit it.
/// The navigator is the expanded child: screens, dialogs and the game board
/// lay out above the banner. Bottom safe-area padding is taken by the banner
/// slot, and removed from [child], so screens do not pad twice.
///
/// [child] also sees a [MediaQuery] size without the banner, so screens that
/// adapt to the screen height adapt to the height they really have.
///
/// While the keyboard is open the banner stays loaded but takes no space,
/// so text fields can use the room.
class GameBannerHost extends StatelessWidget {
  const GameBannerHost({super.key, required this.child, this.banner});

  /// Space between the app's controls and the ad, so a missed tap on a button
  /// does not open the ad.
  static const gap = 8.0;

  static const _background = Color(0xFF0A2566);

  final Widget child;

  /// Replaces the live ad. Tests pass a placeholder so layout can be checked
  /// without the Mobile Ads SDK.
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final showBanner = banner != null || AdPolicy.mobileAdsSupported;
    if (!showBanner) return child;

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: LayoutBuilder(
              builder: (context, constraints) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(size: constraints.biggest),
                child: child,
              ),
            ),
          ),
        ),
        Offstage(
          offstage: keyboardOpen,
          child: ColoredBox(
            color: _background,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              child: Padding(
                padding: const EdgeInsets.only(top: gap),
                child: banner ?? const AnchoredBannerAd(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
