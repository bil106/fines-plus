import 'package:core_data/core_data.dart';
import 'package:fines_plus/core/config/app_config.dart';
import 'package:fines_plus/core/extensions/subscription_helper.dart';
import 'package:fines_plus/core/services/ad_consent.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdBannerWidget extends StatefulWidget {
  final AdSize size;

  const AdBannerWidget({super.key, this.size = AdSize.largeBanner});

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoading = false;
  bool _isAdFree = true;
  bool _checkingSubscription = true;

  @override
  void initState() {
    super.initState();
    _checkSubscriptionAndLoadAd();
  }

  Future<void> _checkSubscriptionAndLoadAd() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _checkingSubscription = false);
      return;
    }

    final adFree = await SubscriptionHelper.isUserSubscribed(user.uid);

    if (!mounted) return;

    setState(() {
      _isAdFree = adFree;
      _checkingSubscription = false;
    });

    if (!adFree && await AdConsent.canRequestAds() && mounted) {
      _loadBanner();
    }
  }

  void _loadBanner() {
    if (_bannerAd != null || _isLoading) return;
    _isLoading = true;

    _bannerAd = BannerAd(
      adUnitId: AdHelper.bannerAdUnitId(context.read<AppConfig>().bannerAdUnitIdAndroid),
      size: widget.size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (mounted) setState(() => _isLoading = false);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _bannerAd = null;
              _isLoading = false;
            });
          }
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingSubscription || _isAdFree) {
      return const SizedBox.shrink();
    }

    if (_bannerAd == null) {
      return const SizedBox.shrink();
    }

    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: _bannerAd!.size.width.toDouble(),
        height: _bannerAd!.size.height.toDouble(),
        child: AdWidget(ad: _bannerAd!),
      ),
    );
  }
}
