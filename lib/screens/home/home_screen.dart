import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../widgets/game_background.dart';
import '../widgets/ludo_logo.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // On short screens the logo and spacing shrink and the feature strip goes,
    // so the artwork keeps its room.
    final compact = media.size.height - media.padding.vertical < 660;
    final buttonGap = SizedBox(height: compact ? 10 : 16);
    return GameBackground(
      child: SafeArea(
        child: Column(
          children: [
            SizedBox(height: compact ? 10 : 28),
            LudoLogo(size: compact ? 60 : 80),
            // Board, pawns and dice, centred in whatever space is left.
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Image.asset(
                    'assets/home/hero.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Column(
                children: [
                  GoldButton(
                    label: 'PLAY ON THIS DEVICE',
                    icon: Icons.smartphone,
                    chevron: true,
                    onPressed: () => Navigator.pushNamed(context, '/hotseat'),
                  ),
                  buttonGap,
                  GoldButton(
                    label: 'WI-FI MULTIPLAYER',
                    icon: Icons.wifi_tethering,
                    chevron: true,
                    onPressed: () => Navigator.pushNamed(context, '/local'),
                  ),
                  buttonGap,
                  GoldButton(
                    label: 'SETTINGS',
                    icon: Icons.settings,
                    chevron: true,
                    onPressed: () => Navigator.pushNamed(context, '/settings'),
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 12 : 28),
            if (!compact) ...const [_FeatureRow(), SizedBox(height: 16)],
          ],
        ),
      ),
    );
  }
}

/// "Same rules | Unbiased dice | No internet required" strip at the bottom.
class _FeatureRow extends StatelessWidget {
  const _FeatureRow();

  @override
  Widget build(BuildContext context) {
    Widget divider() =>
        Container(width: 1, height: 64, color: const Color(0x334F7FD8));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          const _Feature(image: 'feature_players', label: 'Same rules'),
          divider(),
          const _Feature(image: 'feature_dice', label: 'Unbiased dice'),
          divider(),
          const _Feature(
            image: 'feature_offline',
            label: 'No internet required',
          ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.image, required this.label});

  final String image;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Image.asset('assets/home/$image.png', width: 48, height: 48),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppFonts.uiStyle(
                size: 12.5,
                weight: 600,
                color: AppColors.subtleText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
