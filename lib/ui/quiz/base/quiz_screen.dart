import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/mini_game_shortcuts.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_app_bar.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_category_list.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_success_view.dart';

// 한 판을 마치고 goNamed로 홈을 새로 열어도 탐색 위치를 복원한다.
final _homeStorage = Provider((ref) => PageStorageBucket());
final _groupProvider = StateProvider((ref) => QuizGroup.guess);
final _gridProvider = StateProvider((ref) => false);

class QuizScreen extends ConsumerWidget {
  static String get routeName => 'quiz';

  const QuizScreen({super.key, this.shortcuts = const []});

  // 실행 경로가 준비된 게임만 순서대로 등록한다.
  final List<MiniGameShortcut> shortcuts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(quizViewModelProvider);
    final theme = ref.watch(themeServiceProvider);
    final group = ref.watch(_groupProvider);
    final grid = ref.watch(_gridProvider);
    final items = state is PaginationSuccess<QuizModel>
        ? state.items
        : null;
    ref.watch(bannerAdViewModelProvider);

    return DefaultLayout(
      needWillPopScope: true,
      needPadding: false,
      needSafeArea: false,
      backgroundColor: theme.color.canvas,
      child: PageStorage(
        bucket: ref.watch(_homeStorage),
        child: CustomScrollView(
          key: const PageStorageKey('quiz-home'),
          slivers: [
            QuizAppBar(items, loadFailed: state is PaginationError),
            const SliverToBoxAdapter(child: QuizSlogan()),
            SliverToBoxAdapter(
              child: MiniGameShortcuts(items: shortcuts),
            ),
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
                          ref.read(_gridProvider.notifier).state =
                              !grid,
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
                group: group,
                grid: grid,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizContent extends ConsumerWidget {
  const _QuizContent({
    required this.state,
    required this.group,
    required this.grid,
  });

  final PaginationState state;
  final QuizGroup group;
  final bool grid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final data = state;
    if (data is PaginationSuccess<QuizModel>) {
      final items = data.items
          .where((item) => item.group == group)
          .toList();
      if (items.isNotEmpty) return QuizSuccessView(items, grid: grid);
    }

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
