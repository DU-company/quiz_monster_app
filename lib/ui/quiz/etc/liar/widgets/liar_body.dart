import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';

class LiarBody extends ConsumerWidget {
  final List<QuizDetailModel> items;
  final int playerCount;
  final bool showAnswer;
  final int currentIndex;
  final Set<int> liarIndices;
  final VoidCallback onReveal;
  const LiarBody({
    super.key,
    required this.playerCount,
    required this.showAnswer,
    required this.currentIndex,
    required this.liarIndices,
    required this.items,
    required this.onReveal,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    if (items.isEmpty) {
      return Expanded(
        child: Center(
          child: Text(
            '표시할 문제가 없습니다.',
            style: theme.typo.quizSubtitle,
          ),
        ),
      );
    }

    // 이전 페이지나 전환 애니메이션에 비밀 단어가 남지 않도록 현재 차례만 그린다.
    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 540;
          final gap = compact ? 16.0 : 32.0;
          final heading = theme.typo.headline3.copyWith(
            color: theme.color.ink,
          );
          final hint = theme.typo.subtitle2.copyWith(
            color: theme.color.subtext,
            height: 1.5,
          );
          final discussion = currentIndex >= playerCount;
          final isLiar = liarIndices.contains(currentIndex);
          return Center(
            child: SingleChildScrollView(
              key: ValueKey((currentIndex, showAnswer)),
              padding: EdgeInsets.symmetric(
                horizontal: theme.layout.pagePadding,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(height: gap),
                  if (discussion) ...[
                    if (showAnswer)
                      QuizTopicIcon(
                        iconUrl: ref.watch(liarMaskUrlProvider),
                        size: compact ? 72 : 96,
                      )
                    else
                      Icon(
                        CupertinoIcons.chat_bubble_2,
                        size: compact ? 72 : 96,
                        color: theme.color.ink,
                      ),
                    SizedBox(height: gap),
                    Text(
                      showAnswer ? '라이어 공개' : '누가 라이어일까요?',
                      textAlign: TextAlign.center,
                      style: heading,
                    ),
                    const SizedBox(height: 16),
                    if (showAnswer) ...[
                      Text(
                        (liarIndices.toList()..sort())
                            .map((i) => '${i + 1}번')
                            .join(', '),
                        textAlign: TextAlign.center,
                        style: heading.copyWith(
                          color: theme.color.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '제시어  ${items.first.answer}',
                        style: hint,
                        textAlign: TextAlign.center,
                      ),
                    ] else
                      Text(
                        '돌아가며 제시어를 설명한 뒤\n라이어로 의심되는 사람을 지목하세요.',
                        style: hint,
                        textAlign: TextAlign.center,
                      ),
                  ] else ...[
                    Text(
                      '${currentIndex + 1} / $playerCount명',
                      style: theme.typo.quizSubtitle,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${currentIndex + 1}번 플레이어',
                      style: heading,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      showAnswer
                          ? '다른 사람에게 보이지 않게 가려 주세요.'
                          : '혼자만 보세요!',
                      style: hint,
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: gap),
                    _RoleCard(
                      compact: compact,
                      visible: showAnswer,
                      isLiar: isLiar,
                      word: items.first.answer,
                      onReveal: onReveal,
                    ),
                  ],
                  SizedBox(height: gap),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RoleCard extends ConsumerWidget {
  const _RoleCard({
    required this.compact,
    required this.visible,
    required this.isLiar,
    required this.word,
    required this.onReveal,
  });

  final bool compact;
  final bool visible;
  final bool isLiar;
  final String word;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final radius = BorderRadius.circular(28);
    final label = !visible
        ? '눌러서 확인'
        : isLiar
        ? '라이어'
        : word;
    final content = Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!visible) ...[
            SvgPicture.asset(
              'assets/img/eyes2.svg',
              height: compact ? 54 : 72,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: 18),
          ] else if (isLiar) ...[
            Center(
              child: QuizTopicIcon(
                iconUrl: ref.watch(liarMaskUrlProvider),
                size: 72,
              ),
            ),
            const SizedBox(height: 18),
          ],
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.typo.headline3.copyWith(
              color: theme.color.ink,
            ),
          ),
        ],
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: context.isTabletLandscape ? 430 : 310,
        minHeight: compact ? 184 : 310,
      ),
      child: Material(
        color: theme.color.mutedSurface,
        borderRadius: radius,
        // 카드로는 역할만 열 수 있고 전달과 토론 시작은 하단 버튼에서만 한다.
        child: visible
            ? content
            : Semantics(
                button: true,
                child: InkWell(
                  borderRadius: radius,
                  onTap: onReveal,
                  child: content,
                ),
              ),
      ),
    );
  }
}
