import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_state.dart';
import 'package:quiz_monster/ui/quiz/etc/measurement/measurement_records.dart';
import 'package:quiz_monster/ui/quiz/result/result_summary.dart';

class ReactionAverageBox extends ConsumerWidget {
  const ReactionAverageBox({
    super.key,
    required this.title,
    required this.state,
    required this.onClose,
  });

  final String title;
  final ReactionState state;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final number = theme.typo.number.copyWith(
      color: theme.color.onPrimary,
      height: 1,
    );
    return ResultHeader(
      title: '$title · 평균',
      onClose: onClose,
      score: Semantics(
        liveRegion: true,
        label: '평균 반응속도 ${state.averageMs}밀리초',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              text: '${state.averageMs}',
              style: number.copyWith(
                fontSize: 112,
                letterSpacing: -4,
              ),
              children: [
                TextSpan(
                  text: ' ms',
                  style: number.copyWith(
                    fontSize: 40,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text('최고 기록', style: theme.typo.quizTitle),
              Text(
                '${state.bestMs} ms',
                style: theme.typo.number.copyWith(
                  fontSize: 26,
                  color: theme.color.primary,
                ),
              ),
            ],
          ),
          Divider(height: 36, color: theme.color.divider),
          MeasurementRecords(
            state.resultList
                .map((value) => value.toString())
                .toList(),
            unit: 'ms',
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
