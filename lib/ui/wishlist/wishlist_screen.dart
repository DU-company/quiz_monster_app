import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_success_view.dart';
import 'package:quiz_monster/ui/wishlist/wishlist_view_model.dart';

class WishlistScreen extends ConsumerWidget {
  static const routeName = 'wishlist';

  const WishlistScreen(this.items, {super.key});
  final List<QuizModel> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(adCountProvider.notifier);
    ref.watch(interstitialAdViewModelProvider.notifier);
    final theme = ref.watch(themeServiceProvider);
    final wishlist = ref.watch(wishlistViewModelProvider);
    final liked = items
        .where((item) => wishlist.contains(item.id))
        .toList();

    return DefaultLayout(
      backgroundColor: theme.color.canvas,
      needPadding: false,
      appBar: sectionAppBar(context, theme, '찜한 퀴즈'),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: context.isTabletLandscape
                ? 660
                : double.infinity,
          ),
          child: CustomScrollView(
            slivers: [
              if (liked.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      22,
                      28,
                      22,
                      10,
                    ),
                    child: Text(
                      '내가 찜한 퀴즈 ${liked.length}개',
                      style: theme.typo.headline3.copyWith(
                        color: theme.color.ink,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                ),
                QuizSuccessView(liked, entry: GameEntry.wishlist),
              ] else
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.all(theme.layout.pagePadding),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SvgPicture.asset(
                          'assets/img/eyes1.svg',
                          width: 77,
                          excludeFromSemantics: true,
                        ),
                        SizedBox(height: theme.layout.gap),
                        Text(
                          '아직 찜한 퀴즈가 없어요',
                          textAlign: TextAlign.center,
                          style: theme.typo.quizTitle,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '좋아하는 퀴즈의 하트를 눌러 보세요.',
                          textAlign: TextAlign.center,
                          style: theme.typo.quizSubtitle,
                        ),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          label: '홈으로',
                          onPressed: () => returnToQuizHome(context),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
