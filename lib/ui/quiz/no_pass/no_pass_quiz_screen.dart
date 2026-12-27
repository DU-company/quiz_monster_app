import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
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
    final wide = context.isTabletLandscape;
    final colors = theme.color;
    final answerLabel = showAnswer ? '정답 숨기기' : '정답 보기';
    final nextLabel = last
        ? (imageFailed && onFinish == null ? '목록으로' : '마치기')
        : '다음 문제';

    Widget arrow(
      String label,
      IconData icon,
      VoidCallback? pressed,
    ) => SizedBox.square(
      dimension: wide ? 72 : theme.layout.buttonHeight,
      child: PrimaryButton(
        label: label,
        backgroundColor: colors.ink,
        foregroundColor: colors.onPrimary,
        onPressed: pressed,
        child: Icon(
          icon,
          size: wide ? 34 : 26,
          color: pressed == null ? colors.inactive : null,
        ),
      ),
    );

    final previous = arrow(
      '이전 문제',
      Icons.chevron_left_rounded,
      !hasCurrentItem || currentIndex == 0 ? null : onPrevPressed,
    );
    final next = !imageFailed && !last
        ? arrow(nextLabel, Icons.chevron_right_rounded, nextAction)
        : SizedBox(
            width: wide ? 92 : null,
            child: PrimaryButton(
              label: nextLabel,
              backgroundColor: imageFailed
                  ? colors.primary
                  : colors.ink,
              onPressed: nextAction,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(nextLabel),
              ),
            ),
          );
    final toggle = PrimaryButton(
      label: answerLabel,
      backgroundColor: colors.ink,
      keepColorsWhenDisabled: true,
      onPressed: hasCurrentItem && canReveal
          ? showAnswerPressed
          : null,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(answerLabel),
      ),
    );
    final question = hasCurrentItem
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
        : const Center(child: Text('표시할 문제가 없습니다.'));
    final answer = hasCurrentItem && showAnswer
        ? _AnswerBox(
            answer: items[currentIndex].answer,
            compact: compact,
          )
        : remainingSeconds == 0
        ? Text(
            '시간 종료',
            textAlign: TextAlign.center,
            style: theme.typo.quizTitle.copyWith(
              color: theme.color.primary,
            ),
          )
        : null;
    // PageView는 회전해도 같은 위치에 유지해 문항, 이미지 로딩과 타이머를 보존한다.
    return QuizDetailLayout(
      limitFooter: false,
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 0),
        child: Row(
          children: [
            if (wide) previous,
            Expanded(
              key: const ValueKey('quiz-question'),
              child: question,
            ),
            if (wide) next,
          ],
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: wide
            ? Center(
                child: SizedBox(
                  width: 680,
                  height: 96,
                  child: Row(
                    children: [
                      if (answer != null) ...[
                        Expanded(child: answer),
                        const SizedBox(width: 16),
                      ],
                      if (!imageFailed)
                        Expanded(
                          child: SizedBox(height: 72, child: toggle),
                        ),
                    ],
                  ),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: compact ? 96 : 144,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment:
                            CrossAxisAlignment.stretch,
                        children: [
                          if (answer != null) Flexible(child: answer),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: theme.layout.buttonHeight,
                    child: Row(
                      spacing: 10,
                      children: [
                        previous,
                        if (!imageFailed)
                          Expanded(flex: 3, child: toggle),
                        if (!imageFailed && !last)
                          next
                        else
                          Expanded(flex: 2, child: next),
                      ],
                    ),
                  ),
                ],
              ),
      ),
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
    if (context.isTabletLandscape) {
      return Container(
        height: 72,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: theme.color.mutedSurface,
          borderRadius: BorderRadius.circular(
            theme.layout.buttonRadius,
          ),
        ),
        child: Row(
          spacing: 16,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('정답', style: theme.typo.quizSubtitle),
            Flexible(
              child: SingleChildScrollView(
                child: Text(
                  answer,
                  textAlign: TextAlign.center,
                  style: theme.typo.quizTitle.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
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
