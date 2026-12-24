import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/const/data.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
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
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) =>
                StartQuizDialog(model: model, entry: entry),
          ),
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

    // 두 칸 중 긴 제목에 맞춰 해당 줄만 늘린다.
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        layout.pagePadding,
        17,
        layout.pagePadding,
        24,
      ),
      sliver: SliverList.separated(
        itemCount: (items.length + 1) ~/ 2,
        separatorBuilder: (_, _) => SizedBox(height: layout.gap),
        itemBuilder: (_, row) {
          final index = row * 2;
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: card(items[index])),
                SizedBox(width: layout.gap),
                Expanded(
                  child: index + 1 < items.length
                      ? card(items[index + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
