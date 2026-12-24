import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';

class PassQuizScreen extends ConsumerStatefulWidget {
  static int playableCount(int available) => available.clamp(0, 30);

  final List<QuizDetailModel> items;
  final PageController pageController;
  final int remainingSeconds;

  const PassQuizScreen({
    super.key,
    required this.items,
    required this.pageController,
    required this.remainingSeconds,
  });

  @override
  ConsumerState<PassQuizScreen> createState() =>
      _PassQuizScreenState();
}

class _PassQuizScreenState extends ConsumerState<PassQuizScreen> {
  late final int? _roundId;
  bool _openingResult = false;

  int get itemCount =>
      PassQuizScreen.playableCount(widget.items.length);

  @override
  void initState() {
    super.initState();
    _roundId = ref.read(quizRoundProvider)?.id;
    _syncItemCount();
  }

  @override
  void didUpdateWidget(covariant PassQuizScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _syncItemCount();
    }
  }

  void _syncItemCount() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(quizRoundProvider)?.id == _roundId) {
        ref
            .read(passViewModelProvider.notifier)
            .setItemCount(itemCount);
      }
    });
  }

  void _openResult() {
    if (_openingResult ||
        ModalRoute.isCurrentOf(context) != true ||
        ref.read(quizRoundProvider)?.id != _roundId) {
      return;
    }
    _openingResult = true;
    context.goNamed(ResultScreen.routeName, extra: _roundId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.read(themeServiceProvider);
    final viewModel = ref.read(passViewModelProvider.notifier);

    /// state
    final state = ref.watch(passViewModelProvider);
    final currentIndex = ref.watch(currentIndexProvider);

    /// boolean
    final isGameOver =
        state.finished ||
        widget.remainingSeconds <= 0 ||
        currentIndex < 0 ||
        currentIndex >= itemCount;

    return QuizDetailLayout(
      body: state.timedOut
          ? const SizedBox.shrink()
          : PageView.builder(
              controller: widget.pageController,
              physics: NeverScrollableScrollPhysics(),
              itemCount: itemCount + 1,
              itemBuilder: (context, index) {
                final lastItem = index == itemCount;
                if (lastItem) {
                  return SizedBox();
                }
                final model = widget.items[index];
                return Center(
                  child: Text(
                    '- ${model.answer} -',
                    textAlign: TextAlign.center,
                    style: theme.typo.headline6.copyWith(
                      fontSize: context.layout(48, mobile: 24),
                    ),
                  ),
                );
              },
            ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (!state.didDrink && !isGameOver) ...[
            PrimaryButton(
              label: '한 잔 마시고 패스 추가🍺',
              onPressed: () => viewModel.addPassByDrinking(),
            ),
            const SizedBox(height: 8),
          ],
          if (isGameOver) _GameOver(onViewResult: _openResult),
          if (!isGameOver)
            _PassFooter(
              passCount: state.passCount,
              isGameOver: isGameOver,
              advancing: state.advancing,
              onNextPage: () {
                final index = ref.read(currentIndexProvider);
                if (widget.remainingSeconds <= 0 ||
                    index < 0 ||
                    index >= itemCount) {
                  return;
                }
                viewModel.onTapCorrect(
                  widget.pageController,
                  widget.items[index].answer,
                );
              },
              onPass: () {
                final index = ref.read(currentIndexProvider);
                if (widget.remainingSeconds <= 0 ||
                    index < 0 ||
                    index >= itemCount) {
                  return;
                }
                viewModel.onTapPass(
                  widget.pageController,
                  widget.items[index].answer,
                );
              },
            ),
        ],
      ),
    );
  }
}

///-----------------------------------------------------------------------------
class _GameOver extends ConsumerWidget {
  final VoidCallback onViewResult;
  const _GameOver({required this.onViewResult});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '💣 GAME OVER 💣',
          textAlign: TextAlign.center,
          style: theme.typo.headline1.copyWith(fontFamily: 'Roboto'),
        ),
        PrimaryButton(label: '결과 보기', onPressed: onViewResult),
      ],
    );
  }
}

class _PassFooter extends StatelessWidget {
  final int passCount;
  final bool isGameOver;
  final bool advancing;
  final VoidCallback onPass;
  final VoidCallback onNextPage;

  const _PassFooter({
    required this.passCount,
    required this.isGameOver,
    required this.advancing,
    required this.onPass,
    required this.onNextPage,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: PrimaryButton(
            foregroundColor: Colors.black,
            backgroundColor: Colors.orange,
            label: 'PASS : $passCount',
            onPressed: passCount <= 0 || isGameOver || advancing
                ? null
                : onPass,
          ),
        ),
        const SizedBox(width: 64),
        Expanded(
          child: PrimaryButton(
            label: 'NEXT ▶',
            onPressed: isGameOver || advancing ? null : onNextPage,
          ),
        ),
      ],
    );
  }
}
