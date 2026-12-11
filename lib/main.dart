import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/ads/ads_bootstrap.dart';
import 'services/ads/interstitial_ads.dart';
import 'services/review/in_app_review_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  final prefs = await SharedPreferences.getInstance();
  final inAppReview = StoreInAppReviewService(prefs: prefs);
  // Consent and SDK startup must not delay the first frame. The banner
  // waits on the same future before its first request, and the interstitial
  // preloads so it can show when a match finishes.
  unawaited(adsBootstrap.prepare());
  unawaited(interstitialAds.preload());
  runApp(
    ProviderScope(
      overrides: [inAppReviewServiceProvider.overrideWithValue(inAppReview)],
      child: const LudoApp(),
    ),
  );
}
