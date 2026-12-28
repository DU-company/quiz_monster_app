import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_screen.dart';
import 'package:quiz_monster/ui/mini_game/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/sense_timer_screen.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_screen.dart';
import 'package:quiz_monster/ui/mini_game/wake/wake_screen.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/mini_game_shortcuts.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_app_bar.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_category_list.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_success_view.dart';

// 한 판을 마치고 goNamed로 홈을 새로 열어도 탐색 위치를 복원한다.
final _homeStorage = Provider((ref) => PageStorageBucket());
final _groupProvider = StateProvider((ref) => QuizGroup.guess);
final _gridProvider = StateProvider((ref) => false);

// 홈 상단만 고정하고 목록 끝의 반동은 기기 기본 동작을 유지한다.
class _HomeScrollPhysics extends ScrollPhysics {
  const _HomeScrollPhysics({super.parent});

  @override
  _HomeScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _HomeScrollPhysics(parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(
    ScrollMetrics position,
    double value,
  ) {
    if (value < position.minScrollExtent) {
      return const ClampingScrollPhysics().applyBoundaryConditions(
        position,
        value,
      );
    }
    return super.applyBoundaryConditions(position, value);
  }
}

class QuizScreen extends ConsumerWidget {
  static String get routeName => 'quiz';

  const QuizScreen({super.key, this.shortcuts});
  final List<MiniGameShortcut>? shortcuts;

  List<MiniGameShortcut> _shortcuts(BuildContext context) =>
      shortcuts ??
      [
        MiniGameShortcut(
          label: '주사위',
          asset: 'assets/icons/mini/dice.svg',
          onTap: () => context.pushNamed(DiceScreen.routeName),
        ),
        MiniGameShortcut(
          label: '윷 던지기',
          asset: 'assets/icons/mini/yut.svg',
          onTap: () => context.pushNamed(YutScreen.routeName),
        ),
        MiniGameShortcut(
          label: '돌림판',
          asset: 'assets/icons/mini/wheel.svg',
          onTap: () => context.pushNamed(WheelScreen.routeName),
        ),
        MiniGameShortcut(
          label: '추첨볼',
          asset: 'assets/icons/mini/balls.svg',
          onTap: () => context.pushNamed(BallDrawScreen.routeName),
        ),
        MiniGameShortcut(
          label: '퀴몬 깨우기',
          asset: 'assets/icons/mini/wake_zz.svg',
          onTap: () => context.pushNamed(WakeScreen.routeName),
        ),
        MiniGameShortcut(
          label: '반응속도',
          asset: 'assets/icons/mini/reaction.svg',
          onTap: () =>
              context.pushNamed(ReactionRateScreen.routeName),
        ),
        MiniGameShortcut(
          label: '감각 타이머',
          asset: 'assets/icons/mini/sense_timer.svg',
          onTap: () => context.pushNamed(SenseTimerScreen.routeName),
        ),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(quizViewModelProvider);
    final theme = ref.watch(themeServiceProvider);
    final group = ref.watch(_groupProvider);
    final grid = ref.watch(_gridProvider);
    final items = state is PaginationSuccess<QuizModel>
        ? state.items
        : null;
    final visibleItems =
        items?.where((item) => item.group == group).toList() ??
        const <QuizModel>[];
    if (items != null && items.isNotEmpty) {
      // 카운트다운과 같은 가용 너비로 미리 준비하고 홈에는 붙이지 않는다.
      final width =
          context.screenSize.width.clamp(
            0.0,
            context.canvasMaxWidth,
          ) -
          MediaQuery.paddingOf(context).horizontal;
      ref.watch(
        bannerAdViewModelProvider((
          placement: AdPlacement.countdownBanner,
          width: width.floor(),
          maxHeight: largeBannerMaxHeight(context).floor(),
          roundId: null,
        )).notifier,
      );
    }
    ref.watch(adCountProvider.notifier);
    ref.watch(interstitialAdViewModelProvider.notifier);

    final wide = context.isTabletLandscape;
    final header = QuizAppBar(
      items,
      loadFailed: state is PaginationError,
    );
    final shortcuts = MiniGameShortcuts(
      items: _shortcuts(context),
      sidebar: wide,
    );
    final catalog = <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            theme.layout.pagePadding,
            13,
            theme.layout.gap,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '퀴즈',
                  style: theme.typo.headline6.copyWith(
                    color: theme.color.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: grid ? '목록형으로 보기' : '카드형으로 보기',
                icon: Icon(
                  grid
                      ? Icons.format_list_bulleted_rounded
                      : Icons.grid_view_rounded,
                ),
                color: theme.color.ink,
                onPressed: () =>
                    ref.read(_gridProvider.notifier).state = !grid,
              ),
            ],
          ),
        ),
      ),
      QuizCategoryList(
        currentIndex: group.index,
        onPressed: (index) =>
            ref.read(_groupProvider.notifier).state =
                QuizGroup.values[index],
      ),
      SliverSafeArea(
        top: false,
        sliver: _QuizContent(
          state: state,
          items: visibleItems,
          grid: grid,
        ),
      ),
    ];
    final home = CustomScrollView(
      key: PageStorageKey(wide ? 'quiz-home-wide' : 'quiz-home'),
      physics: const _HomeScrollPhysics(),
      slivers: [
        header,
        if (wide)
          SliverFillRemaining(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: (context.screenSize.width * .31).clamp(
                    264.0,
                    354.0,
                  ),
                  child: SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: shortcuts,
                  ),
                ),
                VerticalDivider(width: 1, color: theme.color.divider),
                Expanded(
                  child: CustomScrollView(
                    key: const PageStorageKey('landscape-catalog'),
                    primary: false,
                    slivers: catalog,
                  ),
                ),
              ],
            ),
          )
        else ...[
          SliverToBoxAdapter(child: shortcuts),
          ...catalog,
        ],
      ],
    );

    return DefaultLayout(
      needWillPopScope: true,
      needPadding: false,
      needSafeArea: false,
      backgroundColor: theme.color.canvas,
      child: AnchoredBannerLayout(
        placement: AdPlacement.homeBanner,
        enabled: visibleItems.any(
          (quiz) => quiz.id > 0 && quiz.type != null,
        ),
        child: PageStorage(
          bucket: ref.watch(_homeStorage),
          child: home,
        ),
      ),
    );
  }
}

class _QuizContent extends ConsumerWidget {
  const _QuizContent({
    required this.state,
    required this.items,
    required this.grid,
  });

  final PaginationState state;
  final List<QuizModel> items;
  final bool grid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final data = state;
    if (items.isNotEmpty) return QuizSuccessView(items, grid: grid);

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: EdgeInsets.all(theme.layout.pagePadding),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (data is PaginationLoading)
              CircularProgressIndicator(
                color: theme.color.primary,
                semanticsLabel: '퀴즈 목록 불러오는 중',
              )
            else ...[
              Text(
                data is PaginationError
                    ? data.message
                    : '아직 이 분류에 등록된 퀴즈가 없어요.',
                textAlign: TextAlign.center,
                style: theme.typo.quizSubtitle,
              ),
              if (data is PaginationError) ...[
                SizedBox(height: theme.layout.gap),
                PrimaryButton(
                  label: '다시 시도',
                  onPressed: () => ref
                      .read(quizViewModelProvider.notifier)
                      .getQuizList(),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
