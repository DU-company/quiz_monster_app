import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/core/utils/data_utils.dart';

class TimerWidget extends ConsumerWidget {
  final AnimationController animationController;
  final int remainingSeconds;
  final Widget? counter;
  const TimerWidget({
    super.key,
    required this.animationController,
    required this.remainingSeconds,
    this.counter,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    final time = Text(
      '${DataUtils.formatTime(minutes)}:${DataUtils.formatTime(seconds)}',
      semanticsLabel:
          '남은 시간 ${minutes == 0 ? "" : "$minutes분 "}$seconds초',
      style: theme.typo.number.copyWith(
        color: remainingSeconds <= 3 ? colors.primary : colors.ink,
        fontSize: 19,
      ),
    );
    final bar = ExcludeSemantics(
      child: AnimatedBuilder(
        animation: animationController,
        builder: (_, _) => LinearProgressIndicator(
          value: 1 - animationController.value,
          minHeight: 5,
          borderRadius: BorderRadius.circular(4),
          color: colors.primary,
          backgroundColor: colors.mutedSurface,
        ),
      ),
    );
    // 문항 순서가 없는 경우에는 시간과 막대를 한 줄에 둔다.
    if (counter == null) {
      return Row(
        children: [
          Expanded(child: bar),
          const SizedBox(width: 12),
          time,
        ],
      );
    }
    return Column(
      children: [
        bar,
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: counter!),
            time,
          ],
        ),
      ],
    );
  }
}
