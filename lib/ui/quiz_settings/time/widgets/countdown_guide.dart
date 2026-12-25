import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_state.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_quiz_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

typedef CountdownGuide = ({String settings, String tip});

CountdownGuide? guideFor(QuizRound round, int? itemCount) {
  final difficulty = '난이도 ${levelLabel(round.level)}';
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
        settings: '$difficulty   ·   문제당 $time$count',
        tip: round.type == QuizType.image
            ? '사진 보고 정답 맞히기'
            : '질문을 읽고 정답 말하기',
      );
    case QuizType.pass:
      if (time.isEmpty || passes == null) return null;
      final pass = passes == 0 ? '패스 없음' : '패스 $passes회';
      return (
        settings: '총 $time   ·   $pass$count',
        tip: '시간 안에 최대한 많이 맞히기',
      );
    case QuizType.liar:
      if (players == null || liars == null) return null;
      return (
        settings: '참가자 $players명   ·   라이어 $liars명',
        tip: '자기 차례에만 화면 확인',
      );
    case QuizType.reaction:
      return (settings: '유효 측정 5회', tip: '초록색으로 바뀌는 순간 누르기');
    case QuizType.fly:
      if (time.isEmpty) return null;
      return (
        settings:
            '$difficulty   ·   문제당 $time   ·   $flyQuestionsPerRound문제',
        tip: '화면 속 파리 수 세기',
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
    final white = theme.color.onPrimary;
    final label = switch (step) {
      null => '준비됐나요?',
      0 => 'START!',
      _ => '$step',
    };
    final style = switch (step) {
      null => theme.typo.headline1.copyWith(
        fontSize: context.layout(56.0, mobile: 38.0),
      ),
      0 => theme.typo.number.copyWith(
        fontSize: context.layout(122.0, mobile: 84.0),
      ),
      _ => theme.typo.number.copyWith(
        fontSize: context.layout(320.0, mobile: 232.0),
      ),
    };
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.layout.pagePadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 28,
            child: LayoutBuilder(
              builder: (context, box) => FittedBox(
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
                          color: white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        guide?.settings ?? '게임이 곧 시작됩니다',
                        textAlign: TextAlign.center,
                        style: theme.typo.subtitle1.copyWith(
                          color: white,
                          fontWeight: theme.typo.semiBold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 18,
            child: Center(
              child: SvgPicture.asset(
                'assets/img/eyes2.svg',
                width: context.layout(132.0, mobile: 98.0),
                excludeFromSemantics: true,
              ),
            ),
          ),
          Expanded(
            flex: 36,
            child: Semantics(
              liveRegion: true,
              label: step == 0 ? '시작' : label,
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: style.copyWith(height: 1.05, color: white),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 18,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                guide?.tip ?? '',
                style: theme.typo.subtitle1.copyWith(color: white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
