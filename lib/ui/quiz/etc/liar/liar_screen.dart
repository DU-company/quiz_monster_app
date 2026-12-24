import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/page_controller_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/widgets/liar_app_bar.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/widgets/liar_body.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/widgets/liar_footer.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/widgets/show_answer_dialog.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_view_model.dart';

class LiarGameScreen extends ConsumerWidget {
  final String title;
  final List<QuizDetailModel> items;
  const LiarGameScreen({
    super.key,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    /// State
    final liarIndices = ref.watch(liarViewModelProvider);
    final playerCount = ref.watch(playerViewModelProvider);
    final currentIndex = ref.watch(currentIndexProvider);
    final roundId = ref.read(quizRoundProvider)?.id;

    final pageController = ref.watch(pageControllerProvider);

    /// Boolean
    final showAnswer = ref.watch(showAnswerProvider);
    final isLastPage = currentIndex >= playerCount;
    final isBeforeLastPage = currentIndex + 1 >= playerCount;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (ModalRoute.of(context)?.isCurrent ?? false)) {
          onBackPressed(context, ref);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiarAppBar(
            label: title,
            onBackPressed: () => onBackPressed(context, ref),
          ),
          QuizDetailLayout(
            body: Column(
              children: [
                LiarBody(
                  pageController: pageController,
                  playerCount: playerCount,
                  showAnswer: showAnswer,
                  currentIndex: currentIndex,
                  liarIndices: liarIndices,
                  items: items,
                  isLastPage: isLastPage,
                  onTapButton: isLastPage
                      ? () => showAnswerDialog(context, ref)
                      : () {
                          if (ref.read(currentIndexProvider) ==
                              currentIndex) {
                            ref
                                    .read(showAnswerProvider.notifier)
                                    .state =
                                true;
                          }
                        },
                ),
              ],
            ),
            footer: isLastPage
                ? _finishButton(context, ref, roundId, liarIndices)
                : LiarFooter(
                    isBeforeLastPage: isBeforeLastPage,
                    onNext: (items.isEmpty || !showAnswer)
                        ? null
                        : () => onNext(ref, currentIndex),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _finishButton(
    BuildContext context,
    WidgetRef ref,
    int? roundId,
    Set<int> liarIndices,
  ) {
    if (!ref.read(showAnswerProvider) || items.isEmpty) {
      return const SizedBox.shrink();
    }
    return PrimaryButton(
      label: '라운드 마치기',
      onPressed: () {
        if (ModalRoute.of(context)?.isCurrent != true ||
            !ref.read(showAnswerProvider) ||
            ref.read(currentIndexProvider) !=
                ref.read(playerViewModelProvider)) {
          return;
        }
        // 최종 공개 뒤 사용자가 마친 판만 완료로 기록한다.
        final completed = ref
            .read(quizRoundProvider.notifier)
            .complete(
              roundId,
              liarIndices: liarIndices,
              word: items.first.answer,
            );
        if (completed) {
          context.goNamed(ResultScreen.routeName, extra: roundId);
        }
      },
    );
  }

  void showAnswerDialog(BuildContext context, WidgetRef ref) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    showDialog(
      context: context,
      builder: (context) => ShowAnswerDialog(
        showAnswer: () {
          if (ModalRoute.of(context)?.isCurrent != true) return;
          context.pop();
          ref.read(showAnswerProvider.notifier).state = true;
        },
      ),
    );
  }

  void onNext(WidgetRef ref, int currentIndex) {
    if (!ref.read(showAnswerProvider) ||
        ref.read(currentIndexProvider) != currentIndex) {
      return;
    }
    ref.read(showAnswerProvider.notifier).state = false;
    ref
        .read(currentIndexProvider.notifier)
        .update((index) => index + 1);
    ref.read(pageControllerProvider.notifier).nextPage();
  }

  void onBackPressed(BuildContext context, WidgetRef ref) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final roundId = ref.read(quizRoundProvider)?.id;
    showDialog(
      context: context,
      builder: (context) => ExitDialog(
        onTapConfirm: () {
          if (ModalRoute.of(context)?.isCurrent != true) return;
          context.pop();
          // 사용자가 확인한 중도 종료만 기록한다.
          ref.read(quizRoundProvider.notifier).exit(roundId);
          ref.read(currentIndexProvider.notifier).state = 0;
          ref.read(showAnswerProvider.notifier).state = false;
          context.goNamed(QuizScreen.routeName);
        },
      ),
    );
  }
}
