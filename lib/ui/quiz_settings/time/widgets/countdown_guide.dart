import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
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
    case QuizType.publicGood:
      final settings = round.publicGood;
      if (settings == null) return null;
      return (
        settings:
            '참가자 $players명   ·   ${settings.disclose ? "결과에 번호 공개" : "익명 투표"}',
        tip: '자기 차례에만 화면 확인',
      );
    case QuizType.liar:
      if (players == null || liars == null) return null;
      return (
        settings: '참가자 $players명   ·   라이어 $liars명',
        tip: '자기 차례에만 화면 확인',
      );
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
    required this.progress,
  });

  final String title;
  final CountdownGuide? guide;
  final int? step;
  final ValueListenable<double> progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final gap = theme.layout.pagePadding;
    final wide = context.isTabletLandscape;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 26,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: gap),
            child: Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: wide ? 80 : 62,
                  child: LayoutBuilder(
                    builder: (context, box) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: box.maxWidth,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.typo.headline1.copyWith(
                                fontSize: context.layout(
                                  36.0,
                                  mobile: 25.0,
                                ),
                                color: theme.color.onPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              guide?.settings ?? '게임이 곧 시작됩니다',
                              style: theme.typo.subtitle1.copyWith(
                                fontSize: context.layout(
                                  21.0,
                                  mobile: 16.0,
                                ),
                                color: theme.color.onPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: wide ? 20 : 38,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: ClipRect(
                      child: Align(
                        heightFactor: .87,
                        widthFactor: 1,
                        alignment: Alignment.topCenter,
                        child: SvgPicture.asset(
                          'assets/img/eyes2.svg',
                          width: context.layout(132.0, mobile: 88.0),
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 74,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.color.canvas,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gap),
              child: Column(
                children: [
                  Expanded(
                    flex: 8,
                    child: LayoutBuilder(
                      builder: (context, box) => Center(
                        child: SizedBox.square(
                          dimension: math.min(
                            box.maxHeight * .8,
                            context.layout(404.0, mobile: 270.0),
                          ),
                          child: _CountdownDial(
                            step: step,
                            progress: progress,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          guide?.tip ?? '',
                          style: theme.typo.subtitle1.copyWith(
                            fontSize: context.layout(
                              23.0,
                              mobile: 17.0,
                            ),
                            color: theme.color.subtext,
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
      ],
    );
  }
}

class _CountdownDial extends ConsumerWidget {
  const _CountdownDial({required this.step, required this.progress});

  final int? step;
  final ValueListenable<double> progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final label = switch (step) {
      null => '준비됐나요?',
      0 => 'START!',
      _ => '$step',
    };
    return Semantics(
      liveRegion: true,
      label: step == 0 ? '시작' : label,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final diameter = box.biggest.shortestSide;
          final style = step == null
              ? theme.typo.headline1
              : theme.typo.number;
          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<double>(
                    valueListenable: progress,
                    builder: (_, value, _) =>
                        CircularProgressIndicator(
                          value: value,
                          color: theme.color.primary,
                          backgroundColor: theme.color.mutedSurface,
                          strokeCap: StrokeCap.round,
                          strokeWidth: (diameter * .022).clamp(
                            4.0,
                            8.0,
                          ),
                        ),
                  ),
                ),
              ),
              FractionallySizedBox(
                widthFactor: .82,
                heightFactor: .82,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: style.copyWith(
                      height: 1.05,
                      color: step == 0
                          ? theme.color.primary
                          : theme.color.ink,
                      fontSize:
                          diameter *
                          switch (step) {
                            null => .145,
                            0 => .245,
                            _ => .64,
                          },
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
