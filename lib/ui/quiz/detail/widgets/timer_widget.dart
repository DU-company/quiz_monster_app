import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/core/utils/data_utils.dart';

class TimerWidget extends ConsumerWidget {
  final AnimationController animationController;
  final int remainingSeconds;
  final bool inline;
  const TimerWidget({
    super.key,
    required this.animationController,
    required this.remainingSeconds,
    this.inline = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    if (inline) {
      return Text(
        '${DataUtils.formatTime(minutes)}:${DataUtils.formatTime(seconds)}',
        semanticsLabel:
            '남은 시간 ${minutes == 0 ? "" : "$minutes분 "}$seconds초',
        style: theme.typo.number.copyWith(
          color: remainingSeconds <= 3 ? colors.primary : colors.ink,
          fontSize: 19,
        ),
      );
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: SizedBox.square(
            dimension: 52,
            child: AnimatedBuilder(
              animation: animationController,
              builder: (_, _) => CircularProgressIndicator(
                value: animationController.value,
                strokeWidth: 4.5,
                color: colors.onPrimary,
                backgroundColor: Colors.white24,
              ),
            ),
          ),
        ),
        Text(
          DataUtils.formatTime(remainingSeconds),
          style: theme.typo.headline6,
        ),
      ],
    );
  }
}
