import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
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
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/replay_dialog.dart';

class ReactionRateScreen extends ConsumerStatefulWidget {
  const ReactionRateScreen({super.key});

  @override
  ConsumerState<ReactionRateScreen> createState() =>
      _ReactionRateScreenState();
}

class _ReactionRateScreenState
    extends ConsumerState<ReactionRateScreen> {
  bool _replayPending = false;

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.read(reactionViewModelProvider.notifier);
    final reactionState = ref.watch(reactionViewModelProvider);
    ref.watch(interstitialAdViewModelProvider.notifier);

    // 단계 끝
    final isStepOver =
        reactionState.isGreen && reactionState.result.isNotEmpty;
    // 게임 끝
    final isGameOver =
        reactionState.currentStep == 5 &&
        reactionState.result.isNotEmpty;

    if (!isGameOver && reactionState.currentStep == 1) {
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          /// AppBar
          ReactionAppBar(
            onTapBack: () => onTapBack(context),
            step: reactionState.currentStep,
          ),
          // UI 멈춤 방지
          CircularProgressIndicator(color: Colors.transparent),
          QuizDetailLayout(
            /// Body
            body: isGameOver
                ? ReactionAverageBox(
                    testResults: reactionState.resultList,
                  )
                : ReactionCircle(
                    onTapCircle: viewModel.onTapCircle,
                    isGreen: reactionState.isGreen,
                    label: reactionState.result,
                  ),

            /// Footer
            footer: PrimaryButton(
              label: isGameOver ? '다시 시작' : '다음',
              onPressed: isStepOver
                  ? isGameOver
                        ? () => shoReplayDialog(context, ref)
                        : viewModel.onTapNext
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  void onTapBack(BuildContext context) {
    final roundId = ref.read(quizRoundProvider)?.id;
    final game = ref.read(reactionViewModelProvider);
    final finished = game.resultList.length == 5;
    showDialog(
      context: context,
      builder: (context) => ExitDialog(
        onTapConfirm: () {
          context.pop();
          // 평균 결과에서 나가면 중도 종료로 집계하지 않는다.
          if (!finished) {
            ref.read(quizRoundProvider.notifier).exit(roundId);
          }
          context.goNamed(QuizScreen.routeName);
        },
      ),
    );
  }

  void shoReplayDialog(BuildContext context, WidgetRef ref) {
    if (_replayPending ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }
    _replayPending = true;
    var confirmed = false;
    showDialog(
      context: context,
      builder: (context) {
        return RecationReplayDialog(
          onTapReplay: () {
            if (confirmed) return;
            confirmed = true;
            context.pop();
            ref
                .read(quizRoundProvider.notifier)
                .start(
                  replay: true,
                  onContinue: () {
                    if (!mounted ||
                        ModalRoute.of(this.context)?.isCurrent !=
                            true) {
                      return;
                    }
                    _replayPending = false;
                    ref
                        .read(reactionViewModelProvider.notifier)
                        .resetScreen();
                  },
                );
          },
        );
      },
    ).whenComplete(() {
      if (!confirmed) _replayPending = false;
    });
  }
}
