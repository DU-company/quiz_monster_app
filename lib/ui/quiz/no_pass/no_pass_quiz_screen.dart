import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import '../../common/widgets/primary_button.dart';
import '../detail/widgets/quiz_detail_card.dart';
import '../detail/widgets/quiz_detail_success_view.dart';

class NoPassQuizScreen extends ConsumerWidget {
  final PageController pageController;
  final int remainingSeconds;
  final VoidCallback onNextPressed;
  final VoidCallback onPrevPressed;
  final VoidCallback showAnswerPressed;
  final List<QuizDetailModel> items;
  final ValueChanged<int>? onPageChanged;
  final int? imageAttempt;
  final ValueChanged<bool>? onImageResult;
  final bool imageFailed;
  final bool canReveal;
  final VoidCallback? onReturnToList;
  final VoidCallback? onFinish;

  const NoPassQuizScreen({
    super.key,
    required this.pageController,
    required this.remainingSeconds,
    required this.onNextPressed,
    required this.onPrevPressed,
    required this.showAnswerPressed,
    required this.items,
    this.onPageChanged,
    this.imageAttempt,
    this.onImageResult,
    this.imageFailed = false,
    this.canReveal = true,
    this.onReturnToList,
    this.onFinish,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showAnswer = ref.watch(showAnswerProvider);
    final currentIndex = ref.watch(currentIndexProvider);
    final hasCurrentItem =
        currentIndex >= 0 && currentIndex < items.length;
    final last = currentIndex + 1 == items.length;
    final nextAction = switch ((hasCurrentItem, last, imageFailed)) {
      (true, false, _) => onNextPressed,
      (true, true, true) => onFinish ?? onReturnToList,
      (true, true, false) when canReveal => onFinish,
      _ => null,
    };
    final failure = last
        ? '마지막 문제의 이미지를 불러오지 못했어요.'
        : '이미지를 불러오지 못했어요. 다음 문제로 넘어가 주세요.';
    return QuizDetailLayout(
      body: hasCurrentItem
          ? PageView.builder(
              allowImplicitScrolling: true,
              controller: pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged:
                  onPageChanged ??
                  (index) =>
                      ref.read(currentIndexProvider.notifier).state =
                          index,
              itemCount: items.length,
              itemBuilder: (_, index) {
                final active = index == currentIndex;
                return QuizDetailCard(
                  detail: items[index],
                  index: index,
                  imageAttempt: active ? imageAttempt : null,
                  onImageResult: active ? onImageResult : null,
                  imageFailureMessage: active && imageFailed
                      ? failure
                      : null,
                );
              },
            )
          : const Center(child: Text('표시할 문제가 없습니다.')),
      footer: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (hasCurrentItem)
            _AnswerBox(
              showAnswer: showAnswer && canReveal,
              answer: items[currentIndex].answer,
            ),
          _TimeOver(remainingSeconds: remainingSeconds),
          _Footer(
            onPrevPressed: !hasCurrentItem || currentIndex == 0
                ? null
                : onPrevPressed,
            showAnswerPressed: hasCurrentItem && canReveal
                ? showAnswerPressed
                : null,
            nextLabel: last
                ? (imageFailed && onFinish == null ? '목록으로' : '마치기')
                : (imageFailed ? '다음 문제' : '다음 ▶️'),
            onNextPressed: nextAction,
          ),
        ],
      ),
    );
  }
}

class _TimeOver extends ConsumerWidget {
  final int remainingSeconds;
  const _TimeOver({required this.remainingSeconds});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: Text(
        remainingSeconds == 0 ? '💣 TIME OVER 💣' : "",
        textAlign: TextAlign.center,
        style: theme.typo.headline3.copyWith(fontFamily: 'Roboto'),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final VoidCallback? onPrevPressed;
  final VoidCallback? showAnswerPressed;
  final VoidCallback? onNextPressed;
  final String nextLabel;
  const _Footer({
    required this.nextLabel,
    required this.onPrevPressed,
    required this.showAnswerPressed,
    required this.onNextPressed,
  });

  @override
  Widget build(BuildContext context) {
    return context.layout(
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          PrimaryButton(label: '◀️ 이전', onPressed: onPrevPressed),
          const SizedBox(width: 8),
          Expanded(
            child: PrimaryButton(
              label: '정답',
              onPressed: showAnswerPressed,
            ),
          ),
          const SizedBox(width: 8),
          PrimaryButton(label: nextLabel, onPressed: onNextPressed),
        ],
      ),
      desktop: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: '◀️ 이전',
                  onPressed: onPrevPressed,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: PrimaryButton(
                  label: nextLabel,
                  onPressed: onNextPressed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: '정답', onPressed: showAnswerPressed),
        ],
      ),
    );
  }
}

class _AnswerBox extends ConsumerWidget {
  final bool showAnswer;
  final String answer;
  const _AnswerBox({required this.showAnswer, required this.answer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);
    return Text(
      showAnswer ? 'A) $answer' : '',
      textAlign: TextAlign.center,
      style: theme.typo.headline6.copyWith(
        fontSize: context.layout(32, mobile: 22),
      ),
    );
  }
}
