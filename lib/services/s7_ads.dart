import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Google-provided test ad units only. Replace after an adult sets up
/// the publisher account and production app/ad unit IDs.
class S7Ads {
  static const bannerUnitId = 'ca-app-pub-3940256099942544/6300978111';
  static const interstitialUnitId = 'ca-app-pub-3940256099942544/1033173712';
  static const rewardedUnitId = 'ca-app-pub-3940256099942544/5224354917';

  static DateTime? _lastInterstitialAt;
  static InterstitialAd? _interstitial;
  static bool _loadingInterstitial = false;

  static Future<void> initialize() async {
    await MobileAds.instance.initialize();
    _loadInterstitial();
  }

  static Future<bool> plusIsActive() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return false;
    try {
      final row = await Supabase.instance.client
          .from('profiles')
          .select('plus_until')
          .eq('user_id', user.id)
          .maybeSingle();
      final untilValue = row == null ? '' : (row['plus_until'] ?? '').toString();
      final until = DateTime.tryParse(untilValue);
      return until != null && until.isAfter(DateTime.now());
    } catch (_) {
      // Fail closed: do not show ads if entitlement lookup fails.
      return true;
    }
  }

  static void _loadInterstitial() {
    if (_loadingInterstitial || _interstitial != null) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitial = ad;
          _loadingInterstitial = false;
        },
        onAdFailedToLoad: (_) {
          _loadingInterstitial = false;
        },
      ),
    );
  }

  /// Call only at a natural break between screens, never during a match,
  /// registration, sign-in, or other critical flow.
  static Future<void> showInterstitialIfAllowed() async {
    if (await plusIsActive()) return;
    final now = DateTime.now();
    if (_lastInterstitialAt != null &&
        now.difference(_lastInterstitialAt!) < const Duration(minutes: 5)) {
      return;
    }
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _lastInterstitialAt = now;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  /// Optional reward ad. Grant only a non-cash, non-purchasable in-app reward.
  static Future<void> showRewarded({
    required void Function(RewardItem reward) onEarned,
  }) async {
    if (await plusIsActive()) return;
    RewardedAd.load(
      adUnitId: rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) => ad.dispose(),
            onAdFailedToShowFullScreenContent: (ad, _) => ad.dispose(),
          );
          ad.show(onUserEarnedReward: (_, reward) => onEarned(reward));
        },
        onAdFailedToLoad: (_) {},
      ),
    );
  }
}

class S7BannerAd extends StatefulWidget {
  const S7BannerAd({super.key});

  @override
  State<S7BannerAd> createState() => _S7BannerAdState();
}

class _S7BannerAdState extends State<S7BannerAd> {
  BannerAd? _banner;
  bool _checked = false;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final plus = await S7Ads.plusIsActive();
    if (!mounted || plus) {
      if (mounted) setState(() => _checked = true);
      return;
    }
    final banner = BannerAd(
      adUnitId: S7Ads.bannerUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _banner = ad as BannerAd;
            _show = true;
            _checked = true;
          });
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) setState(() => _checked = true);
        },
      ),
    );
    banner.load();
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked || !_show || _banner == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: SizedBox(
          width: _banner!.size.width.toDouble(),
          height: _banner!.size.height.toDouble(),
          child: AdWidget(ad: _banner!),
        ),
      ),
    );
  }
}
