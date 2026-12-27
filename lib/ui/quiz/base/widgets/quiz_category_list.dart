import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/const/data.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';

class QuizCategoryList extends ConsumerWidget {
  const QuizCategoryList({
    super.key,
    required this.onPressed,
    required this.currentIndex,
  });

  final ValueChanged<int> onPressed;
  final int currentIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final label = theme.typo.subtitle2;
    final height =
        MediaQuery.textScalerOf(context).scale(label.fontSize!) *
            1.3 +
        22;
    return SliverToBoxAdapter(
      child: DefaultTabController(
        initialIndex: currentIndex,
        length: CATEGORIES.length,
        child: TabBar(
          key: const PageStorageKey('quiz-categories'),
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStateProperty<Color?>.fromMap({
            WidgetState.focused: null,
            WidgetState.any: Colors.transparent,
          }),
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          padding: EdgeInsets.symmetric(
            horizontal: theme.layout.pagePadding - 11,
          ),
          labelPadding: const EdgeInsets.symmetric(horizontal: 11),
          indicatorSize: TabBarIndicatorSize.label,
          indicatorWeight: 2.5,
          indicatorColor: theme.color.primary,
          dividerColor: theme.color.divider,
          labelColor: theme.color.primary,
          unselectedLabelColor: theme.color.subtext,
          labelStyle: label.copyWith(fontWeight: theme.typo.semiBold),
          unselectedLabelStyle: label,
          onTap: onPressed,
          tabs: [
            for (final category in CATEGORIES)
              Tab(
                height: height.clamp(48.0, double.infinity),
                text: category,
              ),
          ],
        ),
      ),
    );
  }
}
