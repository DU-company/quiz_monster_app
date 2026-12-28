import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/page_controller_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/detail_timer_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/image_load_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/detail_app_bar.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_state.dart';
import 'package:quiz_monster/ui/quiz/no_pass/no_pass_quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

final showAnswerProvider = StateProvider.autoDispose<bool>(
  (ref) => false,
);

final currentIndexProvider = StateProvider<int>((ref) => 0);

// 프레임마다 숫자 타이머와 같은 경과 시간을 읽는다.
class _TimerProgress extends Simulation {
  _TimerProgress(this.timer);
  final DetailTimerViewModel timer;

  @override
  double x(double time) => timer.progress;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) =>
      !timer.isRunning || timer.remaining == Duration.zero;
}

class QuizDetailSuccessView extends ConsumerStatefulWidget {
  final QuizModel quiz;
  final List<QuizDetailModel> items;
  const QuizDetailSuccessView({
    super.key,
    required this.quiz,
    required this.items,
  });

  @override
  ConsumerState<QuizDetailSuccessView> createState() =>
      _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizDetailSuccessView>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        GameVisibility<QuizDetailSuccessView> {
  ImageLoadViewModel? _imageLoader;
  late QuizSound _sound;
  late final AnimationController animationController;
  late final int? _roundId;
  bool _warned = false;
  bool _moving = false;
  bool _leaving = false;
  bool _review = false;
  int _flyIndex = 0;
  bool get _lastFlyQuestion => _flyIndex == flyQuestionsPerRound - 1;
  bool _flyRevealed = false;
  int _sequence = 1;

  bool get _isImage => widget.quiz.type == QuizType.image;
  late final _timerProvider = detailTimerViewModelProvider((
    roundId: _roundId,
    waitForImage: _isImage,
  ));
  DetailTimerViewModel get _timer =>
      ref.read(_timerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _roundId = ref.read(quizRoundProvider)?.id;
    animationController = AnimationController(vsync: this);
    if (!_isImage) {
      animationController.animateWith(_TimerProgress(_timer));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _warnIfNeeded();
      });
    }
  }

  @override
  void onGameActivityChanged(bool active) {
    if (_leaving) return;
    _imageLoader?.setActive(active);
    _timer.setActive(active);
    if (!active) {
      if (_warned) _sound.stop();
      _warned = false;
      animationController.value = _timer.progress;
    } else if (_timer.isRunning) {
      animationController.animateWith(_TimerProgress(_timer));
      _warnIfNeeded();
    }
  }

  @override
  void dispose() {
    if (_warned) _sound.stop();
    animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(currentIndexProvider);
    final remainingSeconds = ref.watch(_timerProvider);
    final pageController = ref.watch(pageControllerProvider);
    ref.watch(timeViewModelProvider);
    _sound = ref.watch(warningSoundProvider);
    ref.listen(_timerProvider, (_, seconds) {
      if (_leaving) return;
      if (seconds == 0) {
        _stop();
        if (widget.quiz.type == QuizType.pass) {
          ref.read(passViewModelProvider.notifier).finish();
        }
      } else if (seconds <= 3) {
        _warnIfNeeded();
      }
    });

    if (widget.quiz.type == QuizType.pass) {
      ref.listen(passViewModelProvider, (_, pass) {
        if (!pass.finished || _leaving) return;
        // 마지막 답과 시간 만료 중 먼저 확정된 결과만 보존한다.
        if (ref
            .read(quizRoundProvider.notifier)
            .complete(_roundId, pass: pass)) {
          _stop();
        }
      });
    }
    final lastNumber = switch (widget.quiz.type) {
      QuizType.question => widget.items.length,
      QuizType.pass => PassQuizScreen.playableCount(
        widget.items.length,
      ),
      _ => null,
    };
    // 랜덤 출제도 현재 문항의 난이도를 사용한다. 파리 세기는 문항 없이 진행된다.
    final level = switch (widget.quiz.type) {
      QuizType.image || QuizType.question
          when currentIndex >= 0 &&
              currentIndex < widget.items.length =>
        widget.items[currentIndex].level,
      QuizType.fly => ref.watch(levelProvider),
      _ => null,
    };
    if (!_leaving && !_moving && currentIndex + 1 == lastNumber) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            _leaving ||
            _moving ||
            ModalRoute.isCurrentOf(context) != true ||
            ref.read(currentIndexProvider) != currentIndex) {
          return;
        }
        // 텍스트는 마지막 페이지가 표시된 뒤 한 번만 집계한다.
        ref
            .read(quizRoundProvider.notifier)
            .lastQuestion(_roundId, currentIndex + 1);
      });
    }

    final attempt = (
      roundId: _roundId,
      index: currentIndex,
      sequence: _sequence,
    );
    final imageState = _isImage && !_moving && !_leaving
        ? ref.watch(imageLoadProvider(attempt))
        : null;
    _imageLoader = imageState == ImageLoadState.waiting
        ? ref.read(imageLoadProvider(attempt).notifier)
        : null;
    _imageLoader?.setActive(gameActive);
    final waiting = _imageLoader != null && gameActive;

    return GameExitScope(
      canOpen: () => !_leaving,
      onOpen: () => setExitDialogVisible(true),
      onCancel: () => setExitDialogVisible(false),
      onConfirm: _leave,
      builder: (requestExit) => Column(
        children: [
          DetailAppBar(
            title: widget.quiz.title,
            level: level,
            itemLength: widget.quiz.type == QuizType.fly
                ? flyQuestionsPerRound
                : lastNumber ?? widget.items.length,
            currentIndex: widget.quiz.type == QuizType.fly
                ? _flyIndex
                : currentIndex,
            animationController: animationController,
            remainingSeconds: remainingSeconds,
            onBackPressed: requestExit,
          ),
          if (widget.quiz.type == QuizType.pass)
            PassQuizScreen(
              items: widget.items,
              pageController: pageController,
              remainingSeconds: remainingSeconds,
              hasTimeLeft: () => _timer.remaining > Duration.zero,
            ),
          if (_isImage || widget.quiz.type == QuizType.question)
            NoPassQuizScreen(
              items: widget.items,
              remainingSeconds: remainingSeconds,
              pageController: pageController,
              onNextPressed: () => _move(1),
              onPrevPressed: () => _move(-1),
              onPageChanged: _pageChanged,
              showAnswerPressed: showAnswerPressed,
              imageAttempt: waiting ? _sequence : null,
              onImageResult: waiting
                  ? (ok) => _imageResult(attempt, ok)
                  : null,
              imageFailed:
                  imageState == ImageLoadState.failed ||
                  imageState == ImageLoadState.timedOut,
              onRetryImage: () => _retryImage(attempt),
              canReveal:
                  !_moving &&
                  (!_isImage || imageState == ImageLoadState.visible),
              onReturnToList: _leave,
              onFinish:
                  _isImage &&
                      ref
                              .read(quizRoundProvider.notifier)
                              .displayedImageCount ==
                          0
                  ? null
                  : _finish,
            ),
          if (widget.quiz.type == QuizType.fly)
            FlyScreen(
              key: ValueKey((_roundId, _flyIndex)),
              active: gameActive && !_leaving,
              revealed: _flyRevealed,
              showAnswerPressed: _revealFlies,
              isLast: _lastFlyQuestion,
              onNext: _nextFlyQuestion,
              remainingSeconds: remainingSeconds,
            ),
        ],
      ),
    );
  }

  void _retryImage(ImageAttempt attempt) {
    if (!mounted ||
        _moving ||
        _leaving ||
        !gameActive ||
        attempt.sequence != _sequence ||
        ref.read(quizRoundProvider)?.id != attempt.roundId) {
      return;
    }
    // 같은 문항에 새 대기 한도를 주고 이전 시도의 지연 응답을 무시한다.
    setState(() => _sequence++);
  }

  void _imageResult(ImageAttempt attempt, bool success) {
    if (!mounted ||
        _leaving ||
        _moving ||
        !gameActive ||
        _sequence != attempt.sequence ||
        ref.read(currentIndexProvider) != attempt.index ||
        ref.read(quizRoundProvider)?.id != attempt.roundId ||
        ref.read(showAnswerProvider)) {
      return;
    }
    final accepted = ref
        .read(imageLoadProvider(attempt).notifier)
        .resolve(success);
    if (!accepted || !success) return;
    final id = attempt.roundId;
    if (id != null &&
        ref.read(quizRoundProvider)?.quizId == widget.quiz.id) {
      // 활성 문항의 첫 표시가 확정된 뒤에만 기록한다.
      ref
          .read(quizRoundProvider.notifier)
          .imageDisplayed(id, attempt.index);
      if (attempt.index + 1 == widget.items.length) {
        // 마지막 이미지도 실제 표시한 경우에만 도달로 인정한다.
        ref
            .read(quizRoundProvider.notifier)
            .lastQuestion(id, widget.items.length);
      }
    }
    if (_review) return;
    _timer.startTimer();
    animationController.animateWith(_TimerProgress(_timer));
    _warnIfNeeded();
  }

  void _warnIfNeeded() {
    if (_leaving ||
        _warned ||
        !_timer.isRunning ||
        !gameActive ||
        _timer.remaining > const Duration(seconds: 3) ||
        _timer.remaining == Duration.zero ||
        ref.read(showAnswerProvider)) {
      return;
    }
    _warned = true;
    _sound.play(const Duration(seconds: 3) - _timer.remaining);
  }

  void _stop() {
    if (_warned) _sound.stop();
    _warned = false;
    _timer.stopTimer();
    animationController.value = _timer.progress;
  }

  void _move(int direction) {
    final next = ref.read(currentIndexProvider) + direction;
    if (_moving ||
        _leaving ||
        next < 0 ||
        next >= widget.items.length) {
      return;
    }
    setState(() => _moving = true);
    _prepareQuestion(review: direction < 0);
    final pages = ref.read(pageControllerProvider.notifier);
    if (_review) {
      pages.previousPage();
    } else {
      pages.nextPage();
    }
  }

  void _prepareQuestion({required bool review}) {
    _review = review;
    _sequence++;
    if (_isImage || _review) {
      _stop();
      ref.read(showAnswerProvider.notifier).state = false;
      _timer.resetTimer();
      animationController.reset();
    } else {
      _restartQuestionTimer();
    }
  }

  void _pageChanged(int index) {
    if (_leaving) return;
    final previous = ref.read(currentIndexProvider);
    if (previous == index) return;
    // 접근성 이동은 버튼의 _move를 거치지 않는다. 버튼 이동은 이미 초기화했다.
    if (!_moving) _prepareQuestion(review: index < previous);
    _moving = false;
    ref.read(currentIndexProvider.notifier).state = index;
  }

  void _restartQuestionTimer() {
    _stop();
    ref.read(showAnswerProvider.notifier).state = false;
    _timer.restartTimer();
    animationController.animateWith(_TimerProgress(_timer));
    _warnIfNeeded();
  }

  void _revealFlies() {
    if (_leaving || !gameActive || _flyRevealed) return;
    _stop();
    setState(() => _flyRevealed = true);
  }

  void _nextFlyQuestion() {
    if (_leaving || !gameActive || !_flyRevealed) return;
    if (!_lastFlyQuestion) {
      setState(() {
        _flyIndex++;
        _flyRevealed = false;
      });
      _restartQuestionTimer();
      return;
    }

    final round = ref.read(quizRoundProvider);
    final rounds = ref.read(quizRoundProvider.notifier);
    if (round == null ||
        round.id != _roundId ||
        round.type != QuizType.fly ||
        !rounds.canPlay(widget.quiz.id)) {
      return;
    }
    // 다섯 번째 정답 이후 다시하기에서만 광고와 준비 카운트다운을 거친다.
    setState(() => _leaving = true);
    ref.read(levelProvider.notifier).state = round.level;
    rounds.start(
      replay: true,
      duration: round.duration,
      onContinue: () {
        if (!mounted || ModalRoute.isCurrentOf(context) != true) {
          return;
        }
        context.goNamed(TimeCountScreen.routeName);
      },
    );
  }

  void showAnswerPressed() {
    if (_moving || _leaving || !gameActive) return;
    if (_isImage) {
      final attempt = (
        roundId: _roundId,
        index: ref.read(currentIndexProvider),
        sequence: _sequence,
      );
      if (ref.read(imageLoadProvider(attempt)) !=
          ImageLoadState.visible) {
        return;
      }
    }
    _stop();
    final answer = ref.read(showAnswerProvider.notifier);
    answer.state = !answer.state;
  }

  void _finish() {
    if (_leaving ||
        _moving ||
        ModalRoute.isCurrentOf(context) != true ||
        ref.read(currentIndexProvider) + 1 != widget.items.length) {
      return;
    }
    // 마지막 도달과 별개로 사용자가 마치기를 선택하면 완료한다.
    if (!ref
        .read(quizRoundProvider.notifier)
        .complete(_roundId, count: widget.items.length)) {
      return;
    }
    _leaving = true;
    _stop();
    context.goNamed(ResultScreen.routeName, extra: _roundId);
  }

  void _leave() {
    if (_leaving || !mounted) return;
    setState(() => _leaving = true);
    // 확정된 결과를 닫는 경우에는 판 관리자가 중도 종료를 무시한다.
    ref.read(quizRoundProvider.notifier).exit(_roundId);
    if (widget.quiz.type == QuizType.pass) {
      ref.read(passViewModelProvider.notifier).reset();
    }
    _stop();
    ref.read(showAnswerProvider.notifier).state = false;
    ref.read(levelProvider.notifier).state = null;
    ref.read(currentIndexProvider.notifier).state = 0;
    context.goNamed(QuizScreen.routeName);
  }
}
