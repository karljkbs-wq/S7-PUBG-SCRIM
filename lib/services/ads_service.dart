import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob integration for S7 SCRIM.
/// Debug builds always use Google's sample ad units; release builds use S7 units.
class S7Ads {
  S7Ads._();

  static const String _appOpenId = 'ca-app-pub-6972726816128035/5210325887';
  static const String _interstitialId = 'ca-app-pub-6972726816128035/3705672523';
  static const String _rewardedId = 'ca-app-pub-6972726816128035/4896987779';

  static const String _testAppOpenId = 'ca-app-pub-3940256099942544/を?';
  static const String _testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';
  static const String _testRewardedId = 'ca-app-pub-3940256099942544/5224354917';

  static bool _initialized = false;
  static AppOpenAd? _appOpenAd;
  static InterstitialAd? _interstitialAd;
  static RewardedAd? _rewardedAd;
  static bool _appOpenShown = false;

  static String get appOpenId => kDebugMode ? 'ca-app-pub-3940256099942544/3926954992' : _appOpenId;
  static String get interstitialId => kDebugMode ? _testInterstitialId : _interstitialId;
  static String get rewardedId => kDebugMode ? _testRewardedId : _rewardedId;

  static Future<void> initialize() async {
    if (_initialized) return;
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
    );
    await MobileAds.instance.initialize();
    _initialized = true;
    loadAppOpen();
    loadInterstitial();
    loadRewarded();
  }

  static void loadAppOpen() {
    if (!_initialized || _appOpenAd != null || _appOpenShown) return;
    AppOpenAd.load(
      adUnitId: appOpenId,
      request: const AdRequest(nonPersonalizedAds: true),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenAd = ad;
          if (!_appOpenShown) showAppOpen();
        },
        onAdFailedToLoad: (error) => debugPrint('S7 App Open failed: $error'),
      ),
    );
  }

  static void showAppOpen() {
    final ad = _appOpenAd;
    if (ad == null || _appOpenShown) return;
    _appOpenAd = null;
    _appOpenShown = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) { ad.dispose(); },
      onAdFailedToShowFullScreenContent: (ad, error) { ad.dispose(); },
    );
    ad.show();
  }

  static void loadInterstitial() {
    if (!_initialized || _interstitialAd != null) return;
    InterstitialAd.load(
      adUnitId: interstitialId,
      request: const AdRequest(nonPersonalizedAds: true),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitialAd = ad,
        onAdFailedToLoad: (error) => debugPrint('S7 Interstitial failed: $error'),
      ),
    );
  }

  /// Waits until the interstitial is dismissed. Registration may continue if
  /// the ad is unavailable; an ad failure must never trap a player.
  static Future<void> showInterstitialIfReady() async {
    final ad = _interstitialAd;
    if (ad == null) {
      loadInterstitial();
      return;
    }
    _interstitialAd = null;
    final completer = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        loadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
    );
    ad.show();
    await completer.future;
  }

  static void loadRewarded() {
    if (!_initialized || _rewardedAd != null) return;
    RewardedAd.load(
      adUnitId: rewardedId,
      request: const AdRequest(nonPersonalizedAds: true),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (error) => debugPrint('S7 Rewarded failed: $error'),
      ),
    );
  }

  /// Returns true only when AdMob confirms that the reward was earned.
  static Future<bool> showRewarded() async {
    final ad = _rewardedAd;
    if (ad == null) {
      loadRewarded();
      return false;
    }
    _rewardedAd = null;
    final completer = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadRewarded();
        if (!completer.isCompleted) completer.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        loadRewarded();
        if (!completer.isCompleted) completer.complete(false);
      },
    );
    ad.show(onUserEarnedReward: (_, reward) { earned = true; });
    return completer.future;
  }
}
