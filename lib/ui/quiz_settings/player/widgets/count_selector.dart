import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/widgets/setting_stepper.dart';

class CountSelector extends ConsumerWidget {
  const CountSelector({
    super.key,
    required this.label,
    required this.hint,
    required this.count,
    required this.minimum,
    required this.maximum,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final int count;
  final int minimum;
  final int maximum;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.typo.quizTitle),
        const SizedBox(height: 4),
        Text(hint, style: theme.typo.quizSubtitle),
      ],
    );
    final selector = SettingStepper(
      compact: true,
      label: label,
      semanticValue: '$count명',
      value: count,
      display: Text(
        '$count',
        style: theme.typo.number.copyWith(fontSize: 23),
      ),
      minimum: minimum,
      maximum: maximum,
      onChanged: onChanged,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth <
              152 + MediaQuery.textScalerOf(context).scale(120)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [copy, const SizedBox(height: 12), selector],
            );
          }
          return Row(
            children: [
              Expanded(child: copy),
              SizedBox(width: 148, child: selector),
            ],
          );
        },
      ),
    );
  }
}
