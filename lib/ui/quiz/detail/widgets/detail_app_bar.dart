import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/timer_widget.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

class DetailAppBar extends ConsumerWidget {
  final String title;
  final int itemLength;
  final int currentIndex;
  final int? level;
  final AnimationController animationController;
  final int remainingSeconds;
  final VoidCallback onBackPressed;

  const DetailAppBar({
    super.key,
    required this.title,
    required this.itemLength,
    required this.currentIndex,
    this.level,
    required this.animationController,
    required this.remainingSeconds,
    required this.onBackPressed,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final appBar = sectionAppBar(
      context,
      theme,
      title,
      backTooltip: '게임 종료',
      onBack: onBackPressed,
    );
    final number = itemLength > 0
        ? (currentIndex + 1).clamp(1, itemLength)
        : null;
    return Column(
      children: [
        SizedBox(height: appBar.preferredSize.height, child: appBar),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TimerWidget(
            animationController: animationController,
            remainingSeconds: remainingSeconds,
            counter: number == null ? null : _counter(theme, number),
          ),
        ),
      ],
    );
  }

  Widget _counter(AppTheme theme, int number) {
    final counter = Text.rich(
      TextSpan(
        text: '$number',
        children: [
          TextSpan(
            text: ' / $itemLength',
            style: theme.typo.quizSubtitle.copyWith(fontSize: 16),
          ),
        ],
      ),
      semanticsLabel: '전체 $itemLength문제 중 $number번째',
      style: theme.typo.number.copyWith(fontSize: 19),
    );
    final icon = level == null ? null : levelIconAssets[level];
    if (icon == null) return counter;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            counter,
            Container(
              width: 1,
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: theme.color.divider,
            ),
            SvgPicture.asset(
              icon,
              width: 18,
              height: 18,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 5),
            Text(
              'Lv.$level',
              semanticsLabel: '난이도 $level, ${levelLabel(level)}',
              style: theme.typo.quizTitle.copyWith(fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
