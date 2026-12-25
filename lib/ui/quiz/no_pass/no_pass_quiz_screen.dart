import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_text.dart';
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
  final VoidCallback? onRetryImage;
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
    this.onRetryImage,
    this.canReveal = true,
    this.onReturnToList,
    this.onFinish,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final compact = MediaQuery.sizeOf(context).height < 600;
    final showAnswer = ref.watch(showAnswerProvider) && canReveal;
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
                  onRetry: active ? onRetryImage : null,
                  onImageResult: active ? onImageResult : null,
                  imageFailureMessage: active && imageFailed
                      ? failure
                      : null,
                );
              },
            )
          : const Center(child: Text('표시할 문제가 없습니다.')),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 공개 전에는 정답을 만들지 않고, 같은 높이의 공간만 확보한다.
            SizedBox(
              height: compact ? 96 : 144,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasCurrentItem && showAnswer)
                      Flexible(
                        child: _AnswerBox(
                          answer: items[currentIndex].answer,
                          compact: compact,
                        ),
                      )
                    else if (remainingSeconds == 0)
                      Text(
                        '시간 종료',
                        textAlign: TextAlign.center,
                        style: theme.typo.quizTitle.copyWith(
                          color: theme.color.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: theme.layout.buttonHeight,
              child: _Footer(
                onPrevPressed: !hasCurrentItem || currentIndex == 0
                    ? null
                    : onPrevPressed,
                showAnswerPressed: hasCurrentItem && canReveal
                    ? showAnswerPressed
                    : null,
                showAnswer: showAnswer,
                imageFailed: imageFailed,
                last: last,
                nextLabel: last
                    ? (imageFailed && onFinish == null
                          ? '목록으로'
                          : '마치기')
                    : '다음 문제',
                onNextPressed: nextAction,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends ConsumerWidget {
  final VoidCallback? onPrevPressed;
  final VoidCallback? showAnswerPressed;
  final VoidCallback? onNextPressed;
  final bool showAnswer;
  final bool imageFailed;
  final bool last;
  final String nextLabel;
  const _Footer({
    required this.last,
    required this.nextLabel,
    required this.onPrevPressed,
    required this.showAnswerPressed,
    required this.showAnswer,
    required this.imageFailed,
    required this.onNextPressed,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;

    Widget arrow(
      String label,
      IconData icon,
      VoidCallback? onPressed,
    ) {
      return SizedBox.square(
        dimension: theme.layout.buttonHeight,
        child: PrimaryButton(
          label: label,
          backgroundColor: colors.ink,
          foregroundColor: colors.onPrimary,
          onPressed: onPressed,
          child: Icon(
            icon,
            size: 26,
            color: onPressed == null ? colors.inactive : null,
          ),
        ),
      );
    }

    final answerLabel = showAnswer ? '정답 숨기기' : '정답 보기';
    return Row(
      children: [
        arrow('이전 문제', Icons.chevron_left_rounded, onPrevPressed),
        const SizedBox(width: 10),
        if (!imageFailed) ...[
          Expanded(
            flex: 3,
            child: PrimaryButton(
              label: answerLabel,
              backgroundColor: colors.ink,
              // 전환·이미지 로딩 중에도 버튼 색은 유지하되 정답 공개는 막는다.
              keepColorsWhenDisabled: true,
              onPressed: showAnswerPressed,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(answerLabel),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        if (!imageFailed && !last)
          arrow(nextLabel, Icons.chevron_right_rounded, onNextPressed)
        else
          Expanded(
            flex: 2,
            child: PrimaryButton(
              label: nextLabel,
              backgroundColor: imageFailed
                  ? colors.primary
                  : colors.ink,
              onPressed: onNextPressed,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(nextLabel),
              ),
            ),
          ),
      ],
    );
  }
}

class _AnswerBox extends ConsumerWidget {
  final String answer;
  final bool compact;
  const _AnswerBox({required this.answer, required this.compact});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    return Container(
      decoration: BoxDecoration(
        color: theme.color.mutedSurface,
        borderRadius: BorderRadius.circular(
          theme.layout.buttonRadius,
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(compact ? 10 : 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact) ...[
              Text('정답', style: theme.typo.quizSubtitle),
              const SizedBox(height: 6),
            ],
            Text.rich(
              TextSpan(
                text: keepQuizWordsTogether(answer),
                semanticsLabel: answer,
              ),
              textAlign: TextAlign.center,
              style: theme.typo.quizTitle.copyWith(
                fontSize: compact ? 24 : 28,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
