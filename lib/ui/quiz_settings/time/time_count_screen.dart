import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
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
import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/widgets/countdown_guide.dart';

class TimeCountScreen extends ConsumerStatefulWidget {
  static String routeName = 'time-count';

  const TimeCountScreen({super.key});

  @override
  ConsumerState<TimeCountScreen> createState() =>
      _TimeCountScreenState();
}

class _TimeCountScreenState extends ConsumerState<TimeCountScreen>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        GameVisibility<TimeCountScreen> {
  static const _ready = Duration(milliseconds: 1500);
  static const _counting = Duration(seconds: 3);
  static const _end = Duration(milliseconds: 5500);
  final _clock = GameClock();
  final _progress = ValueNotifier(0.0);
  late final Ticker _ringTicker;
  QuizSound? _playingBeep;
  late final QuizRound? _round;
  int? _step;
  bool _leaving = false;

  // 프레임 수가 아닌 게임 시계로 진행도를 계산해 소리와 숫자에 맞춘다.
  void _syncRing() {
    _progress.value =
        ((_clock.elapsed - _ready).inMicroseconds /
                _counting.inMicroseconds)
            .clamp(0.0, 1.0);
  }

  void _playBeep(Duration offset) {
    if (_playingBeep != null) return;
    final sound = ref.read(countdownBeepProvider);
    _playingBeep = sound;
    sound.play(offset);
  }

  void _stopBeep() {
    _playingBeep?.stop();
    _playingBeep = null;
  }

  @override
  void initState() {
    super.initState();
    _ringTicker = createTicker((_) => _syncRing());
    final round = ref.read(quizRoundProvider);
    _round =
        round != null &&
            ref.read(quizRoundProvider.notifier).canPlay(round.quizId)
        ? round
        : null;
    if (_round == null) return;

    _clock.start();
    _clock.at(_ready, _advance);
  }

  void _advance() {
    if (!mounted || _leaving || !gameActive) return;
    final quiz = ref.read(selectedQuizProvider);
    final round = _round;
    if (round == null ||
        quiz?.type != round.type ||
        ref.read(quizRoundProvider)?.id != round.id ||
        quiz?.id != round.quizId) {
      return;
    }
    final elapsed = _clock.elapsed;
    if (elapsed >= _end) {
      _ringTicker.stop();
      _clock.stop();
      _stopBeep();
      setState(() => _leaving = true);
      context.goNamed(
        QuizDetailScreen.routeName,
        pathParameters: {'qid': '${round.quizId}'},
      );
      return;
    }
    final offset = elapsed - _ready;
    _syncRing();
    if (offset >= _counting) {
      _ringTicker.stop();
    } else if (!_ringTicker.isActive) {
      _ringTicker.start();
    }
    _playBeep(offset);
    setState(() => _step = 3 - offset.inSeconds);
    _clock.at(
      _ready + Duration(seconds: offset.inSeconds + 1),
      _advance,
    );
  }

  @override
  void onGameActivityChanged(bool active) {
    if (_leaving || _round == null) return;
    _clock.setActive(active);
    if (!active) {
      _ringTicker.stop();
      _stopBeep();
      return;
    }
    final elapsed = _clock.elapsed;
    if (_step != null &&
        elapsed < _end &&
        ref.read(quizRoundProvider)?.id == _round.id) {
      _playBeep(elapsed - _ready);
    }
    // 전환 시점에 다른 경로가 덮였더라도 복귀 후 남은 단계를 이어간다.
    _clock.at(elapsed < _ready ? _ready : elapsed, _advance);
  }

  @override
  void dispose() {
    _ringTicker.dispose();
    _progress.dispose();
    _clock.stop();
    _stopBeep();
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
    // 짧은 제한 시간에서도 첫 문제 전에 경고음을 준비한다.
    if (round.duration != null) ref.watch(warningSoundProvider);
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

    // 배너가 늦게 도착해도 숫자와 팁을 옮기지 않는다.
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).vertical;
    final bannerHeight = math.min(90.0, availableHeight * .18);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DefaultLayout(
        needWillPopScope: true,
        needPadding: false,
        needSafeArea: false,
        backgroundColor: theme.color.primary,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: CountdownContent(
                  title: title,
                  guide: guide,
                  step: _step,
                  progress: _progress,
                ),
              ),
              ColoredBox(
                color: theme.color.canvas,
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    height: bannerHeight,
                    child: showBanner
                        ? LayoutBuilder(
                            builder: (context, box) => Align(
                              alignment: Alignment.bottomCenter,
                              child: AdaptiveBanner(
                                placement:
                                    AdPlacement.countdownBanner,
                                width: box.maxWidth.floor(),
                                maxHeight: bannerHeight,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
