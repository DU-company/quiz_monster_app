import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_quiz_screen.dart';

typedef CountdownGuide = ({String settings, String tip});

CountdownGuide? guideFor(QuizRound round, int? itemCount) {
  final level = round.level;
  final difficulty = level == null ? '난이도 무관' : '난이도 $level단계';
  final duration = round.duration;
  final minutes = duration?.inMinutes ?? 0;
  final seconds = (duration?.inSeconds ?? 0) % 60;
  final time = [
    if (minutes > 0) '$minutes분',
    if (seconds > 0) '$seconds초',
  ].join(' ');
  final available = itemCount ?? 0;
  final playable = round.type == QuizType.pass
      ? PassQuizScreen.playableCount(available)
      : available;
  final count = playable > 0 ? '   ·   $playable문제' : '';
  final passes = round.passes;
  final players = round.players;
  final liars = round.liars;
  switch (round.type) {
    case QuizType.image:
    case QuizType.question:
      if (time.isEmpty) return null;
      return (
        settings: '$difficulty   ·   1인 $time$count',
        tip: round.type == QuizType.image
            ? '사진을 보고 정답을 맞혀 보세요'
            : '질문을 읽고 정답을 말해 보세요',
      );
    case QuizType.pass:
      if (time.isEmpty || passes == null) return null;
      final pass = passes == 0 ? '패스 없음' : '패스 $passes회';
      return (
        settings: '총 $time   ·   $pass$count',
        tip: '제한 시간 안에 최대한 많이 맞혀 보세요',
      );
    case QuizType.liar:
      if (players == null || liars == null) return null;
      return (
        settings: '참가자 $players명   ·   라이어 $liars명',
        tip: '자기 차례에만 화면을 확인하세요',
      );
    case QuizType.reaction:
      return (settings: '유효 측정 5회', tip: '초록색으로 바뀌면 누르세요');
    case QuizType.fly:
      if (time.isEmpty) return null;
      return (
        settings: '$difficulty   ·   제한 시간 $time',
        tip: '화면에 나타난 파리 수를 세어 보세요',
      );
  }
}

class CountdownContent extends ConsumerWidget {
  const CountdownContent({
    super.key,
    required this.title,
    required this.guide,
    required this.step,
  });

  final String title;
  final CountdownGuide? guide;
  final int? step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final label = switch (step) {
      null => '준비',
      0 => 'START!',
      _ => '$step',
    };
    final accent = theme.color.tertiary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Expanded(
            flex: 32,
            child: LayoutBuilder(
              builder: (context, box) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: box.maxWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.typo.headline1.copyWith(
                            fontSize: context.layout(
                              36.0,
                              mobile: 26.0,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            guide?.settings ?? '게임이 곧 시작됩니다',
                            style: theme.typo.subtitle1.copyWith(
                              color: accent,
                              fontWeight: theme.typo.semiBold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            flex: 36,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox.square(
                  dimension: context.layout(320.0, mobile: 228.0),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: (step ?? 0) / 3,
                        strokeCap: StrokeCap.round,
                        strokeWidth: 5,
                        backgroundColor: theme.color.text.withValues(
                          alpha: 0.16,
                        ),
                        color: accent,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(26),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(label),
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: const Duration(
                                milliseconds: 180,
                              ),
                              builder: (_, value, child) => Opacity(
                                opacity: value,
                                child: child,
                              ),
                              child: Text(
                                label,
                                style: theme.typo.headline1.copyWith(
                                  height: 1.1,
                                  fontSize: step == null ? 44 : 108,
                                  color: step == 0
                                      ? accent
                                      : theme.color.text,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 32,
            child: Align(
              alignment: const Alignment(0, -0.6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  guide?.tip ?? '',
                  style: theme.typo.subtitle1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
