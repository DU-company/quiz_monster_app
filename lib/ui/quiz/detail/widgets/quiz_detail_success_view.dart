import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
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
import 'package:quiz_monster/ui/quiz/no_pass/no_pass_quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_quiz_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';

final showAnswerProvider = StateProvider.autoDispose<bool>(
  (ref) => false,
);

final currentIndexProvider = StateProvider<int>((ref) => 0);

typedef WarningSound = ({VoidCallback play, VoidCallback stop});

final warningSoundProvider = Provider.autoDispose<WarningSound>((
  ref,
) {
  final player = AudioPlayer();
  ref.onDispose(player.dispose);
  return (
    play: () =>
        unawaited(player.play(AssetSource('three_counts.mp3'))),
    stop: () => unawaited(player.stop()),
  );
});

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
    with SingleTickerProviderStateMixin {
  late final AnimationController animationController;
  late final int? _roundId;
  bool _warned = false;
  bool _moving = false;
  bool _leaving = false;
  bool _review = false;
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
    animationController = AnimationController(
      vsync: this,
      duration: ref.read(timeViewModelProvider),
    );
    if (!_isImage) {
      animationController.forward();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _warnIfNeeded();
      });
    }
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(currentIndexProvider);
    final remainingSeconds = ref.watch(_timerProvider);
    final pageController = ref.watch(pageControllerProvider);
    ref.watch(timeViewModelProvider);
    ref.watch(warningSoundProvider);
    ref.listen(_timerProvider, (_, seconds) {
      if (seconds == 3) _warnIfNeeded();
    });

    final attempt = (
      roundId: _roundId,
      index: currentIndex,
      sequence: _sequence,
    );
    final imageState = _isImage && !_moving && !_leaving
        ? ref.watch(imageLoadProvider(attempt))
        : null;
    final waiting =
        imageState == ImageLoadState.waiting &&
        ModalRoute.isCurrentOf(context) == true;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (ModalRoute.of(context)?.isCurrent ?? false)) {
          onBackPressed();
        }
      },
      child: Column(
        children: [
          DetailAppBar(
            itemLength: widget.items.length,
            currentIndex: currentIndex,
            animationController: animationController,
            remainingSeconds: remainingSeconds,
            onBackPressed: onBackPressed,
          ),
          if (widget.quiz.type == QuizType.pass)
            PassQuizScreen(
              items: widget.items,
              pageController: pageController,
              remainingSeconds: remainingSeconds,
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
              imageFailed: imageState == ImageLoadState.failed,
              canReveal:
                  !_moving &&
                  (!_isImage || imageState == ImageLoadState.visible),
              onReturnToList: _leave,
            ),
          if (widget.quiz.type == QuizType.fly)
            FlyScreen(
              showAnswerPressed: showAnswerPressed,
              onReplay: onReplay,
              remainingSeconds: remainingSeconds,
            ),
        ],
      ),
    );
  }

  void _imageResult(ImageAttempt attempt, bool success) {
    if (!mounted ||
        _leaving ||
        _moving ||
        ModalRoute.isCurrentOf(context) != true ||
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
    }
    if (_review) return;
    _timer.startTimer();
    animationController.forward(from: 0);
    _warnIfNeeded();
  }

  void _warnIfNeeded() {
    if (_leaving ||
        _warned ||
        !_timer.isRunning ||
        ref.read(_timerProvider) != 3 ||
        ref.read(showAnswerProvider)) {
      return;
    }
    _warned = true;
    ref.read(warningSoundProvider).play();
  }

  void _stop() {
    ref.read(warningSoundProvider).stop();
    animationController.stop();
    _timer.stopTimer();
  }

  void _move(int direction) {
    final next = ref.read(currentIndexProvider) + direction;
    if (_moving ||
        _leaving ||
        next < 0 ||
        next >= widget.items.length) {
      return;
    }
    setState(() {
      _moving = true;
      _review = direction < 0;
      _sequence++;
    });
    if (_isImage || _review) {
      _stop();
      ref.read(showAnswerProvider.notifier).state = false;
      if (_isImage) {
        _timer.resetTimer();
        animationController.reset();
        _warned = false;
      }
    } else {
      onReplay();
    }
    final pages = ref.read(pageControllerProvider.notifier);
    if (_review) {
      pages.previousPage();
    } else {
      pages.nextPage();
    }
  }

  void _pageChanged(int index) {
    if (_leaving) return;
    _moving = false;
    ref.read(currentIndexProvider.notifier).state = index;
  }

  void onReplay() {
    _stop();
    _warned = false;
    ref.read(showAnswerProvider.notifier).state = false;
    _timer.restartTimer();
    animationController.forward(from: 0);
    _warnIfNeeded();
  }

  void showAnswerPressed() {
    if (_moving || _leaving) return;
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
    ref.read(showAnswerProvider.notifier).state = true;
  }

  void onBackPressed() {
    if (_leaving || ModalRoute.isCurrentOf(context) != true) return;
    showDialog(
      context: context,
      builder: (_) => ExitDialog(
        onTapConfirm: () {
          context.pop();
          _leave();
        },
      ),
    );
  }

  void _leave() {
    if (_leaving || !mounted) return;
    setState(() => _leaving = true);
    final passEnded =
        widget.quiz.type == QuizType.pass &&
        (ref.read(_timerProvider) <= 0 ||
            ref.read(currentIndexProvider) >= widget.items.length);
    if (!passEnded) {
      // 종료 확인과 마지막 이미지 실패 후 목록 복귀는 완료로 기록하지 않는다.
      ref.read(quizRoundProvider.notifier).exit(_roundId);
    }
    _stop();
    ref.read(showAnswerProvider.notifier).state = false;
    ref.read(levelProvider.notifier).state = null;
    ref.read(currentIndexProvider.notifier).state = 0;
    context.goNamed(QuizScreen.routeName);
  }
}
