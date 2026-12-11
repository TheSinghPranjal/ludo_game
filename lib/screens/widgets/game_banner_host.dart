import 'package:flutter/widgets.dart';

import '../../services/ads/banner_ad_policy.dart';
import 'anchored_banner_ad.dart';

/// Pins a banner under [child] for every route.
///
/// Installed once from [MaterialApp.builder], so new screens inherit it.
/// The navigator is the expanded child: screens, dialogs and the game board
/// lay out above the banner. Bottom safe-area padding is taken by the banner
/// slot, and removed from [child], so screens do not pad twice.
///
/// While the keyboard is open the banner stays loaded but takes no space,
/// so text fields can use the room.
class GameBannerHost extends StatelessWidget {
  const GameBannerHost({super.key, required this.child, this.banner});

  final Widget child;

  /// Replaces the live ad. Tests pass a placeholder so layout can be checked
  /// without the Mobile Ads SDK.
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final showBanner = banner != null || BannerAdPolicy.mobileAdsSupported;
    if (!showBanner) return child;

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: child,
          ),
        ),
        Offstage(
          offstage: keyboardOpen,
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            child: banner ?? const AnchoredBannerAd(),
          ),
        ),
      ],
    );
  }
}
