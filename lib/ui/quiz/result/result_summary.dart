import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/const/data.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

class ResultSummary extends ConsumerWidget {
  const ResultSummary({
    super.key,
    required this.result,
    required this.onClose,
  });

  final QuizResult result;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final gap = theme.layout.pagePadding;
    final type = result.round.type;
    final topic = CATEGORIES[result.group.index];
    final title = result.title.startsWith(topic)
        ? result.title
        : '$topic · ${result.title}';

    Widget centered(Widget child) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: child,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: colors.primary,
          child: centered(
            Padding(
              padding: EdgeInsets.fromLTRB(gap, 4, gap - 10, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '게임 결과',
                      style: theme.typo.quizTitle.copyWith(
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '결과 닫기',
                    onPressed: onClose,
                    color: colors.onPrimary,
                    icon: const Icon(Icons.close_rounded, size: 28),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredBox(
                  color: colors.primary,
                  child: centered(
                    _Record(result: result, title: title),
                  ),
                ),
                centered(
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: gap),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (type == QuizType.pass) ...[
                          _Words('맞힌 단어', result.correctWords),
                          Divider(height: 1, color: colors.divider),
                          _Words('패스한 단어', result.passedWords),
                        ] else if (type == QuizType.liar)
                          _Detail('제시어', result.word!)
                        else ...[
                          _Detail(
                            '난이도',
                            levelLabel(result.round.level),
                          ),
                          Divider(height: 1, color: colors.divider),
                          _Detail(
                            '한 문제당 시간',
                            '${result.round.duration!.inSeconds}초',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Record extends ConsumerWidget {
  const _Record({required this.result, required this.title});
  final QuizResult result;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final gap = theme.layout.pagePadding;
    final compact = MediaQuery.sizeOf(context).height < 680;
    final isLiar = result.round.type == QuizType.liar;
    final liars = result.liarIndices.toList()..sort();
    return LayoutBuilder(
      builder: (context, box) {
        // 숫자가 길어지면 눈이 차지하는 폭을 먼저 줄인다.
        final long = isLiar || result.count >= 10;
        final eyes = (box.maxWidth * (long ? .26 : .35)).clamp(
          72.0,
          compact ? 90.0 : 160.0,
        );
        return Stack(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                gap,
                compact ? 8 : 24,
                gap,
                compact ? 12 : 32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.typo.button),
                  SizedBox(height: compact ? 6 : 12),
                  Padding(
                    padding: EdgeInsets.only(right: eyes),
                    child: isLiar
                        ? Text(
                            liars.map((i) => '${i + 1}번').join(', '),
                            style: theme.typo.headline1.copyWith(
                              fontSize: liars.length > 2 ? 30 : 44,
                            ),
                          )
                        : _Score(result: result, compact: compact),
                  ),
                ],
              ),
            ),
            Positioned(
              right: gap - 6,
              bottom: -eyes * .15,
              child: Transform.rotate(
                angle: -.14,
                child: SvgPicture.asset(
                  'assets/img/eyes_result.svg',
                  width: eyes,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Score extends ConsumerWidget {
  const _Score({required this.result, required this.compact});

  final QuizResult result;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final color = theme.color.onPrimary;
    final isPass = result.round.type == QuizType.pass;
    final count = result.count;
    final correct = result.correctWords.length;
    final number = theme.typo.number.copyWith(
      color: color,
      height: 1,
    );
    return Semantics(
      label: isPass ? '$count개 중 $correct개 정답' : '표시한 문제 $count개',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: compact ? 86 : 150),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              text: '${isPass ? correct : count}',
              style: number.copyWith(
                fontSize: 128,
                letterSpacing: -5,
              ),
              children: [
                if (isPass)
                  TextSpan(
                    text: ' / ',
                    style: number.copyWith(
                      fontSize: 46,
                      letterSpacing: 0,
                      color: color.withValues(alpha: .65),
                    ),
                  ),
                TextSpan(
                  text: isPass ? '$count' : ' 문제',
                  style: isPass
                      ? number.copyWith(
                          fontSize: 54,
                          letterSpacing: -1,
                        )
                      : theme.typo.headline1.copyWith(
                          letterSpacing: -1,
                        ),
                ),
              ],
            ),
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}

class _Words extends ConsumerWidget {
  const _Words(this.label, this.words);
  final String label;
  final List<String> words;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: MediaQuery.sizeOf(context).height < 680 ? 14 : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(label, style: theme.typo.quizTitle),
              Text(
                '${words.length}개',
                style: theme.typo.button.copyWith(
                  color: theme.color.primary,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (words.isEmpty)
            Text('없음', style: theme.typo.quizSubtitle)
          else
            Wrap(
              spacing: 6,
              runSpacing: 8,
              children: [
                for (final word in words)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.color.mutedSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Text(
                        word,
                        style: theme.typo.subtitle2.copyWith(
                          color: theme.color.ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            label,
            style: theme.typo.quizSubtitle.copyWith(fontSize: 16),
          ),
          Text(value, style: theme.typo.quizTitle),
        ],
      ),
    );
  }
}
