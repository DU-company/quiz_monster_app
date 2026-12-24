import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/playable_frame.dart';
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
  @override
  void onGameActivityChanged(bool active) {
    ref.read(reactionViewModelProvider.notifier).setActive(active);
  }

  // 재시작 광고가 닫히기 전까지 평균 기록은 이전 판에 속한다.
  int? _roundId;

  @override
  void initState() {
    super.initState();
    _roundId = ref.read(quizRoundProvider)?.id;
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.read(reactionViewModelProvider.notifier);
    final reactionState = ref.watch(reactionViewModelProvider);
    ref.watch(interstitialAdViewModelProvider.notifier);

    final isStepOver =
        reactionState.isGreen && reactionState.result.isNotEmpty;
    final isGameOver = reactionState.isComplete;

    if (isGameOver) {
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
    } else if (reactionState.currentStep == 1) {
      // 평균 결과와 측정 사이의 전환은 새 판으로 기록하지 않는다.
      recordPlayableFrame(context, ref, QuizType.reaction);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (ModalRoute.of(context)?.isCurrent ?? false)) {
          onTapBack(context);
        }
      },
      child: AnchoredBannerLayout(
        placement: AdPlacement.resultBanner,
        roundId: _roundId,
        enabled: isGameOver,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            /// AppBar
            ReactionAppBar(
              onTapBack: () => onTapBack(context),
              step: reactionState.currentStep,
            ),
            // UI 멈춤 방지
            if (!isGameOver)
              const CircularProgressIndicator(
                color: Colors.transparent,
              ),
            QuizDetailLayout(
              body: Center(
                child: SingleChildScrollView(
                  child: isGameOver
                      ? ReactionAverageBox(
                          testResults: reactionState.resultList,
                        )
                      : ReactionCircle(
                          onTapCircle: viewModel.onTapCircle,
                          isGreen: reactionState.isGreen,
                          label: reactionState.result,
                        ),
                ),
              ),
              footer: isGameOver
                  ? ResultActions(
                      roundId: _roundId,
                      onReactionReplay: () {
                        _roundId = ref.read(quizRoundProvider)?.id;
                        viewModel.resetScreen();
                      },
                    )
                  : PrimaryButton(
                      label: '다음',
                      onPressed: isStepOver
                          ? viewModel.onTapNext
                          : null,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void onTapBack(BuildContext context) {
    if (ModalRoute.isCurrentOf(context) != true) return;
    final roundId = _roundId;
    final finished = ref.read(reactionViewModelProvider).isComplete;
    unawaited(
      withGamePaused(
        () => showDialog<void>(
          context: context,
          builder: (context) => ExitDialog(
            onTapConfirm: () {
              if (ModalRoute.isCurrentOf(context) != true) return;
              context.pop();
              if (finished) {
                leaveResult(this.context, ref);
                return;
              }
              // 평균 결과 이전에 종료한 판만 중도 종료로 기록한다.
              ref.read(quizRoundProvider.notifier).exit(roundId);
              this.context.goNamed(QuizScreen.routeName);
            },
          ),
        ),
      ),
    );
  }
}
