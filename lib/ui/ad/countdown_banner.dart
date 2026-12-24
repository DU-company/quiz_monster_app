import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';

final bannerWidgetBuilderProvider =
    Provider<Widget Function(BannerAd)>(
      (ref) =>
          (ad) => AdWidget(key: ObjectKey(ad), ad: ad),
    );

class CountdownBanner extends ConsumerStatefulWidget {
  final int width;
  final double maxHeight;

  const CountdownBanner({
    super.key,
    required this.width,
    required this.maxHeight,
  });

  @override
  ConsumerState<CountdownBanner> createState() =>
      _CountdownBannerState();
}

class _CountdownBannerState extends ConsumerState<CountdownBanner> {
  final _owner = Object();
  BannerAdViewModel? _claimed;

  @override
  void dispose() {
    _claimed?.release(_owner);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ModalRoute.isCurrentOf(context) != true ||
        ref.watch(
          interstitialAdViewModelProvider.select(
            (status) => status == InterstitialStatus.showing,
          ),
        )) {
      return const SizedBox.shrink();
    }
    final provider = bannerAdViewModelProvider((
      placement: AdPlacement.countdownBanner,
      width: widget.width,
    ));
    final ad = ref.watch(provider);
    if (ad == null ||
        ad.size.width > widget.width ||
        ad.size.height > widget.maxHeight ||
        !ref.read(provider.notifier).claim(ad, _owner)) {
      return const SizedBox.shrink();
    }
    _claimed = ref.read(provider.notifier);
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: ref.watch(bannerWidgetBuilderProvider)(ad),
    );
  }
}
