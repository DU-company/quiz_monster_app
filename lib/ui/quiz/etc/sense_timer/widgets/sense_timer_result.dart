import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz/etc/measurement/measurement_records.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/view_model/sense_timer_state.dart';
import 'package:quiz_monster/ui/quiz/result/result_summary.dart';

class SenseTimerResult extends ConsumerWidget {
  const SenseTimerResult({
    super.key,
    required this.title,
    required this.state,
    required this.onClose,
  });

  final String title;
  final SenseTimerState state;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final number = theme.typo.number.copyWith(
      color: theme.color.onPrimary,
      height: 1,
    );
    final values = state.labels;
    final best = state.bestIndex;
    Widget detail(String label, String value) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(label, style: theme.typo.quizTitle),
        Text(value, style: theme.typo.quizTitle),
      ],
    );
    return ResultHeader(
      title: '$title · 최고 기록',
      onClose: onClose,
      score: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: values[best],
            style: number.copyWith(fontSize: 112, letterSpacing: -4),
            children: [
              TextSpan(
                text: ' 초',
                style: theme.typo.quizTitle.copyWith(
                  fontSize: 40,
                  color: theme.color.onPrimary,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 22),
          detail('목표 시간', '${state.target.inSeconds}초'),
          const SizedBox(height: 12),
          detail('평균 오차', '${state.averageError}초'),
          Divider(height: 36, color: theme.color.divider),
          MeasurementRecords(
            values,
            unit: '초',
            rounds: SenseTimerState.rounds,
            highlightIndex: best,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
