import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/error_message_widget.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/quiz_detail_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_state.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/widgets/countdown_guide.dart';

final countdownBeepProvider = Provider.autoDispose<VoidCallback>((
  ref,
) {
  final player = AudioPlayer();
  ref.onDispose(player.dispose);
  return () => unawaited(player.play(AssetSource('beep.mp3')));
});

class TimeCountScreen extends ConsumerStatefulWidget {
  static String routeName = 'time-count';

  const TimeCountScreen({super.key});

  @override
  ConsumerState<TimeCountScreen> createState() =>
      _TimeCountScreenState();
}

class _TimeCountScreenState extends ConsumerState<TimeCountScreen> {
  late final QuizRound? _round;
  final _timers = <Timer>[];
  int? _step;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final round = ref.read(quizRoundProvider);
    _round =
        round != null &&
            ref.read(quizRoundProvider.notifier).canPlay(round.quizId)
        ? round
        : null;
    if (_round == null) return;

    // 진입 시점에 모두 예약해 광고·문항 응답과 애니메이션이 전환을 늦추지 않게 한다.
    for (var i = 0; i <= 4; i++) {
      _timers.add(
        Timer(Duration(milliseconds: 1500 + 1000 * i), () {
          if (!mounted || ModalRoute.isCurrentOf(context) != true) {
            return;
          }
          final quiz = ref.read(selectedQuizProvider);
          if (quiz?.type != _round.type ||
              ref.read(quizRoundProvider)?.id != _round.id ||
              quiz?.id != _round.quizId) {
            return;
          }
          if (i == 4) {
            setState(() => _leaving = true);
            context.goNamed(
              QuizDetailScreen.routeName,
              pathParameters: {'qid': '${_round.quizId}'},
            );
            return;
          }
          setState(() => _step = 3 - i);
          if (i == 0) ref.read(countdownBeepProvider)();
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final selected = ref.watch(selectedQuizProvider);
    final round = ref.watch(quizRoundProvider);
    if (round == null ||
        round.id != _round?.id ||
        selected == null ||
        selected.id != round.quizId ||
        selected.type != round.type) {
      return DefaultLayout(
        child: ErrorMessageWidget(
          message: '퀴즈를 다시 선택해 주세요.',
          label: '홈으로',
          onTap: () => context.goNamed(QuizScreen.routeName),
        ),
      );
    }

    ref.watch(countdownBeepProvider);
    ref.watch(timeViewModelProvider);
    final detail = ref.watch(
      quizDetailViewModelProvider(round.quizId),
    );
    final local =
        round.type == QuizType.fly || round.type == QuizType.reaction;
    final count =
        detail is QuizDetailSuccess &&
            detail.quiz.id == round.quizId &&
            detail.quiz.type == round.type
        ? detail.items.length
        : null;
    final title = selected.title.trim();
    final guide = guideFor(round, count);
    final showBanner =
        !_leaving &&
        title.isNotEmpty &&
        guide != null &&
        (detail is QuizDetailLoading ||
            (count != null && (local || count > 0)));

    return DefaultLayout(
      needWillPopScope: true,
      needPadding: false,
      backgroundColor: theme.color.secondary,
      child: LayoutBuilder(
        builder: (context, box) {
          return Stack(
            fit: StackFit.expand,
            children: [
              CountdownContent(
                title: title,
                guide: guide,
                step: _step,
              ),
              if (showBanner)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: AdaptiveBanner(
                    placement: AdPlacement.countdownBanner,
                    width: box.maxWidth.floor(),
                    maxHeight: box.maxHeight * 0.18,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
