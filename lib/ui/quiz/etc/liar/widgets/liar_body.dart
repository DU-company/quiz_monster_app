import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';

class LiarBody extends ConsumerWidget {
  final List<QuizDetailModel> items;
  final PageController pageController;
  final int playerCount;
  final bool showAnswer;
  final int currentIndex;
  final Set<int> liarIndices;
  final bool isLastPage;
  final VoidCallback onTapButton;
  const LiarBody({
    super.key,
    required this.pageController,
    required this.playerCount,
    required this.showAnswer,
    required this.currentIndex,
    required this.liarIndices,
    required this.items,
    required this.isLastPage,
    required this.onTapButton,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);

    if (items.isEmpty) {
      return const Expanded(
        child: Center(child: Text('표시할 문제가 없습니다.')),
      );
    }

    return Expanded(
      child: PageView.builder(
        controller: pageController,
        physics: NeverScrollableScrollPhysics(),
        itemCount: playerCount + 1,
        itemBuilder: (context, index) {
          final model = items.first;
          final isLiar = liarIndices.contains(index);
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                /// Label
                Text(
                  index == playerCount && isLastPage && showAnswer
                      ? '라이어 공개'
                      : index == playerCount
                      ? '자유롭게 토론을 진행하세요!'
                      : '혼자만 보세요!',
                  style: theme.typo.headline6,
                ),
                const SizedBox(height: 8),

                /// Box
                _AnswerBox(
                  currentIndex: index,
                  isLiar: isLiar,
                  isLastPage: index == playerCount,
                  showAnswer: showAnswer && currentIndex == index,
                  liarIndices: liarIndices,
                  answer: model.answer,
                  onTapButton: onTapButton,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AnswerBox extends ConsumerWidget {
  final int currentIndex;
  final bool isLiar;
  final bool isLastPage;
  final bool showAnswer;
  final Set<int> liarIndices;
  final String answer;
  final VoidCallback onTapButton;
  const _AnswerBox({
    required this.currentIndex,
    required this.isLiar,
    required this.isLastPage,
    required this.showAnswer,
    required this.liarIndices,
    required this.answer,
    required this.onTapButton,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);
    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!isLastPage)
              Text(
                'PLAYER ${currentIndex + 1}',
                style: theme.typo.subtitle1.copyWith(
                  color: theme.color.secondary,
                ),
              ),
            if (!isLastPage) const SizedBox(height: 16),
            if (showAnswer && isLastPage)
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    '라이어  ${(liarIndices.toList()..sort()).map((i) => '${i + 1}번').join(', ')}\n제시어  $answer',
                    textAlign: TextAlign.center,
                    style: theme.typo.headline6.copyWith(
                      color: theme.color.secondary,
                    ),
                  ),
                ),
              ),
            if (showAnswer && !isLastPage)
              Text(
                isLiar ? '당신은 라이어 입니다.\n있는 힘 껏 아는 척을 해 주세요.' : answer,
                textAlign: TextAlign.center,
                style: theme.typo.headline6.copyWith(
                  color: theme.color.secondary,
                ),
              ),
            if (!showAnswer)
              Center(
                child: PrimaryButton(
                  label: isLastPage ? '토론 끝내고 정답 보기' : '단어 보기',
                  onPressed: onTapButton,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
