import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/timer_widget.dart';

class DetailAppBar extends ConsumerWidget {
  final String title;
  final int itemLength;
  final int currentIndex;
  final AnimationController animationController;
  final int remainingSeconds;
  final VoidCallback onBackPressed;

  const DetailAppBar({
    super.key,
    required this.title,
    required this.itemLength,
    required this.currentIndex,
    required this.animationController,
    required this.remainingSeconds,
    required this.onBackPressed,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final timer = TimerWidget(
      animationController: animationController,
      remainingSeconds: remainingSeconds,
      inline: itemLength > 0,
    );
    // 문항이 없는 파리 세기는 별도 진행 화면을 사용한다.
    if (itemLength == 0) {
      return AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: colors.onPrimary),
          onPressed: onBackPressed,
        ),
        centerTitle: true,
        title: timer,
      );
    }
    final number = (currentIndex + 1).clamp(1, itemLength);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.typo.quizTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: '게임 종료',
                icon: Icon(Icons.close, color: colors.ink),
                onPressed: onBackPressed,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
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
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(
                    text: '$number',
                    children: [
                      TextSpan(
                        text: ' / $itemLength',
                        style: theme.typo.quizSubtitle.copyWith(
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  semanticsLabel: '전체 $itemLength문제 중 $number번째',
                  style: theme.typo.number.copyWith(fontSize: 19),
                ),
              ),
              timer,
            ],
          ),
        ],
      ),
    );
  }
}
