import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';

/// 세로에서는 스크롤 밖 상단, 가로에서는 왼쪽 게임판 하단에만 붙인다.
class MiniGameBannerLayout extends ConsumerWidget {
  const MiniGameBannerLayout({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const placement = AdPlacement.miniGameBanner;
    const maxHeight = 90.0;
    final wide = context.isTabletLandscape;
    final theme = ref.watch(themeServiceProvider);
    final allowed =
        enabled &&
        ModalRoute.isCurrentOf(context) == true &&
        ref.watch(enabledBannerSdkProvider(placement)) != null;
    final extraText =
        (MediaQuery.textScalerOf(context).scale(20) - 20).clamp(
          0.0,
          double.infinity,
        );

    return LayoutBuilder(
      builder: (context, box) {
        // 앱바와 실행 버튼을 피하고, 큰 글자에서도 게임판이 작아지면 생략한다.
        final width = box.maxWidth.floor();
        final minContent = wide
            ? 290 + extraText * 2
            : 480 + extraText * 6;
        final show =
            allowed &&
            width >= 320 &&
            box.maxHeight >=
                minContent + maxHeight + (wide ? 24 : 40);
        final divider = Divider(
          height: 16,
          thickness: 1,
          color: theme.color.divider,
        );
        final banner = SizedBox(
          height: maxHeight,
          child: Center(
            child: AdaptiveBanner(
              placement: placement,
              width: width,
              maxHeight: maxHeight,
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (show && !wide) ...[
              const SizedBox(height: 16),
              banner,
              divider,
              const SizedBox(height: 8),
            ],
            Expanded(child: child),
            if (show && wide) ...[
              const SizedBox(height: 8),
              divider,
              banner,
            ],
          ],
        );
      },
    );
  }
}
