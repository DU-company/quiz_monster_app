import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/playable_frame.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_measurement.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/reaction_app_bar.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/reaction_average_box.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/reaction_circle.dart';
import 'package:quiz_monster/ui/quiz/result/result_actions.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';

class ReactionRateScreen extends ConsumerStatefulWidget {
  const ReactionRateScreen({super.key});

  @override
  ConsumerState<ReactionRateScreen> createState() =>
      _ReactionRateScreenState();
}

class _ReactionRateScreenState
    extends ConsumerState<ReactionRateScreen>
    with WidgetsBindingObserver, GameVisibility<ReactionRateScreen> {
  // 재시작 광고가 닫히기 전까지 평균 기록은 이전 판에 속한다.
  int? _roundId;
  bool _focused = true;

  @override
  void initState() {
    super.initState();
    _roundId = ref.read(quizRoundProvider)?.id;
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.viewId != View.of(context).viewId) return;
    _focused = event.state == ViewFocusState.focused;
    onGameActivityChanged(gameActive);
  }

  @override
  void onGameActivityChanged(bool active) {
    void sync() {
      if (mounted) {
        ref
            .read(reactionViewModelProvider.notifier)
            .setActive(gameActive && _focused);
      }
    }

    // 경로 가림은 didChangeDependencies에서 통지되므로 빌드 중 쓰기를 피한다.
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => sync());
    } else {
      sync();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reactionViewModelProvider);
    final vm = ref.read(reactionViewModelProvider.notifier);
    ref.watch(interstitialAdViewModelProvider.notifier);
    final theme = ref.watch(themeServiceProvider);
    final title =
        ref.watch(selectedQuizProvider)?.title ?? '반응속도 테스트';

    if (state.phase == ReactionPhase.signalRequested) {
      // 기기별 표시 시각과 PointerEvent.timeStamp의 공통 기준은 미검증이다.
      // 프레임 처리 직후와 아래 첫 입력 콜백에서 같은 GameClock으로 근사한다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && gameActive && _focused) {
          vm.signalPresented(state.attempt);
        }
      });
    }
    if (state.isComplete) {
      final roundId = _roundId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            ModalRoute.isCurrentOf(context) != true ||
            !ref.read(reactionViewModelProvider).isComplete) {
          return;
        }
        // 평균을 그린 프레임에서 결과 표시 통계보다 먼저 완료를 확정한다.
        ref.read(quizRoundProvider.notifier).complete(roundId);
      });
    } else if (state.currentStep == 1 && gameActive && _focused) {
      recordPlayableFrame(context, ref, QuizType.reaction);
    }

    return GameExitScope(
      canOpen: () =>
          !state.isComplete ||
          ref.read(quizRoundProvider)?.id == _roundId,
      onOpen: () => setExitDialogVisible(true),
      onCancel: () => setExitDialogVisible(false),
      onConfirm: _leave,
      builder: (requestExit) => Listener(
        // 5번째 입력으로 본문이 교체된 뒤에도 같은 Listener에서 손을 뗀다.
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => vm.hold(event.pointer),
        onPointerUp: (event) => vm.release(event.pointer),
        onPointerCancel: (event) => vm.release(event.pointer),
        child: AnchoredBannerLayout(
          placement: AdPlacement.resultBanner,
          bannerInset: 8,
          roundId: _roundId,
          enabled: state.isComplete,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.isComplete) ...[
                Expanded(
                  child: ReactionAverageBox(
                    title: title,
                    state: state,
                    onClose: requestExit,
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: theme.layout.pagePadding,
                      ),
                      child: ResultActions(
                        roundId: _roundId,
                        onReactionReplay: () {
                          _roundId = ref.read(quizRoundProvider)?.id;
                          vm.resetScreen();
                        },
                      ),
                    ),
                  ),
                ),
              ] else ...[
                ReactionAppBar(
                  title: title,
                  onTapBack: requestExit,
                  step: state.currentStep,
                ),
                Expanded(
                  child: ReactionCircle(
                    state: state,
                    onDown: vm.pointerDown,
                    onNext: vm.onTapNext,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _leave() {
    if (ref.read(reactionViewModelProvider).isComplete) {
      leaveResult(context, ref);
      return;
    }
    ref.read(quizRoundProvider.notifier).exit(_roundId);
    context.goNamed(QuizScreen.routeName);
  }
}
