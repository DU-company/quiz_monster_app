import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/const/data.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_card.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';
import 'package:quiz_monster/ui/wishlist/wishlist_view_model.dart';

/// 홈과 찜에서 같은 퀴즈 선택·찜 동작을 제공한다.
class QuizSuccessView extends ConsumerWidget {
  const QuizSuccessView(
    this.items, {
    super.key,
    this.grid = false,
    this.entry = GameEntry.home,
  });

  final List<QuizModel> items;
  final bool grid;
  final GameEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(themeServiceProvider).layout;
    final wishlist = ref.watch(wishlistViewModelProvider);

    Widget card(QuizModel model) {
      return Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => StartQuizDialog.show(context, model, entry),
          child: QuizCard.fromModel(
            key: ValueKey(model.id),
            model: model,
            grid: grid,
            subtitle: entry == GameEntry.wishlist
                ? CATEGORIES[model.group.index]
                : null,
            isLiked: wishlist.contains(model.id),
            onLikePressed: () => ref
                .read(wishlistViewModelProvider.notifier)
                .toggleLike(model),
          ),
        ),
      );
    }

    if (!grid) {
      return SliverPadding(
        padding: const EdgeInsets.only(top: 2, bottom: 24),
        sliver: SliverList.builder(
          itemCount: items.length,
          itemBuilder: (_, index) => card(items[index]),
        ),
      );
    }

    final columns =
        context.isTabletLandscape && context.screenSize.width >= 1000
        ? 3
        : 2;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        layout.pagePadding,
        17,
        layout.pagePadding,
        24,
      ),
      sliver: SliverList.separated(
        itemCount: (items.length / columns).ceil(),
        separatorBuilder: (_, _) => SizedBox(height: layout.gap),
        itemBuilder: (_, row) {
          final index = row * columns;
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < columns; i++) ...[
                  if (i > 0) SizedBox(width: layout.gap),
                  Expanded(
                    child: index + i < items.length
                        ? card(items[index + i])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
