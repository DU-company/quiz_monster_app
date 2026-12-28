import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';

class MeasurementRecords extends ConsumerWidget {
  const MeasurementRecords(
    this.values, {
    super.key,
    required this.unit,
    this.vertical = false,
    this.rounds = 5,
    this.highlightIndex,
  });
  final bool vertical;
  final List<String> values;
  final String unit;
  final int rounds;
  final int? highlightIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final compact = MediaQuery.sizeOf(context).height < 680;

    Widget cell(int i) {
      final value = i < values.length ? values[i] : null;
      final latest = i == highlightIndex && value != null;
      final spokenUnit = unit == 'ms' ? '밀리초' : unit;
      final record = Semantics(
        label:
            '${i + 1}회차, ${value == null ? "기록 없음" : "$value$spokenUnit"}',
        excludeSemantics: true,
        child: Container(
          decoration: BoxDecoration(
            color: latest ? colors.ink : colors.mutedSurface,
            borderRadius: BorderRadius.circular(12),
          ),
          padding: EdgeInsets.symmetric(
            vertical: compact ? 6 : 10,
            horizontal: vertical ? 16 : 3,
          ),
          child: Flex(
            direction: vertical ? Axis.horizontal : Axis.vertical,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: vertical
                ? MainAxisSize.max
                : MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${i + 1}회',
                  style: theme.typo.body3.copyWith(
                    color: latest ? colors.canvas : colors.subtext,
                    fontWeight: theme.typo.regular,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value ?? '–',
                  maxLines: 1,
                  style: theme.typo.number.copyWith(
                    fontSize: 18,
                    height: 1.15,
                    color: latest ? colors.canvas : colors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      return vertical ? record : Expanded(child: record);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              '측정 기록',
              style: theme.typo.quizTitle.copyWith(fontSize: 16),
            ),
            Text('단위 $unit', style: theme.typo.quizSubtitle),
          ],
        ),
        SizedBox(height: compact ? 8 : 12),
        Flex(
          direction: vertical ? Axis.vertical : Axis.horizontal,
          mainAxisSize: vertical
              ? MainAxisSize.min
              : MainAxisSize.max,
          children: [
            for (var i = 0; i < rounds; i++) ...[
              if (i > 0) const SizedBox(width: 6, height: 6),
              cell(i),
            ],
          ],
        ),
      ],
    );
  }
}
