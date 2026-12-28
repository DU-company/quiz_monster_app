import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';

final bannerWidgetBuilderProvider =
    Provider<Widget Function(BannerAd)>(
      (ref) =>
          (ad) => AdWidget(key: ObjectKey(ad), ad: ad),
    );

// SDK는 안전 영역을 제외하기 전의 화면 높이를 기준으로 크기를 결정한다.
double largeBannerMaxHeight(BuildContext context) =>
    (MediaQuery.sizeOf(context).height * .20).ceilToDouble().clamp(
      50.0,
      150.0,
    );

// 배너 응답 전부터 아래쪽 공간만 확보해 목록과 결과 버튼을 움직이지 않는다.
class AnchoredBannerLayout extends ConsumerWidget {
  const AnchoredBannerLayout({
    super.key,
    required this.placement,
    required this.child,
    this.enabled = true,
    this.bannerInset = 0,
    this.roundId,
  }) : assert(
         placement == AdPlacement.homeBanner ||
             placement == AdPlacement.resultBanner,
       );

  final AdPlacement placement;
  final Widget child;
  final bool enabled;
  final double bannerInset;
  final int? roundId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = placement == AdPlacement.homeBanner;
    final allowed =
        enabled &&
        (home || roundId != null) &&
        ref.watch(enabledBannerSdkProvider(placement)) != null;

    return LayoutBuilder(
      builder: (context, box) {
        final bottom = MediaQuery.paddingOf(context).bottom;
        final side = home ? 8.0 : bannerInset;
        final width = (box.maxWidth - side * 2).floor();
        // 실제 광고에는 SDK 크기만 쓰고, 콘텐츠를 가릴 만큼 크면 생략한다.
        final maxHeight = home
            ? math.min(90.0, (box.maxHeight - bottom) * .15)
            : largeBannerMaxHeight(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: child),
            if (allowed && width > 0 && maxHeight >= 50)
              Padding(
                padding: EdgeInsets.fromLTRB(side, 12, side, bottom),
                child: SizedBox(
                  height: maxHeight,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: AdaptiveBanner(
                      placement: placement,
                      roundId: roundId,
                      width: width,
                      maxHeight: maxHeight,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdaptiveBanner extends ConsumerWidget {
  const AdaptiveBanner({
    super.key,
    required this.placement,
    required this.width,
    required this.maxHeight,
    this.roundId,
  });

  final AdPlacement placement;
  final int width;
  final double maxHeight;
  final int? roundId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 편집·내역 시트는 게임 화면을 유지하고, 다른 페이지에 완전히 가려지면 해제한다.
    final visible = placement == AdPlacement.miniGameBanner
        ? TickerMode.of(context)
        : ModalRoute.isCurrentOf(context) == true;
    if (!visible ||
        ref.watch(
          interstitialAdViewModelProvider.select(
            (status) => status == InterstitialStatus.showing,
          ),
        )) {
      return const SizedBox.shrink();
    }
    if (placement == AdPlacement.resultBanner &&
        (roundId == null ||
            ref.watch(quizRoundProvider.select((r) => r?.id)) !=
                roundId)) {
      return const SizedBox.shrink();
    }
    final slot = (
      placement: placement,
      width: width,
      maxHeight: maxHeight.floor(),
      roundId: roundId,
    );
    return _BannerView(
      key: ValueKey(slot),
      slot: slot,
      maxHeight: maxHeight,
    );
  }
}

class _BannerView extends ConsumerStatefulWidget {
  const _BannerView({
    super.key,
    required this.slot,
    required this.maxHeight,
  });

  final BannerSlot slot;
  final double maxHeight;

  @override
  ConsumerState<_BannerView> createState() => _BannerViewState();
}

class _BannerViewState extends ConsumerState<_BannerView> {
  final _owner = Object();
  BannerAdViewModel? _claimed;

  @override
  void dispose() {
    _claimed?.release(_owner);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider =
        widget.slot.placement == AdPlacement.miniGameBanner
        ? miniGameBannerAdViewModelProvider((widget.slot, _owner))
        : bannerAdViewModelProvider(widget.slot);
    final ad = ref.watch(provider);
    if (ad == null ||
        ad.size.width > widget.slot.width ||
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
