import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/wheel_weights.dart';

class WheelWeightEditor extends ConsumerWidget {
  const WheelWeightEditor({
    super.key,
    required this.labels,
    required this.rowKeys,
    required this.values,
    required this.onChanged,
    required this.onReorder,
  });

  final Map<int, String> labels;
  final List<Key> rowKeys;
  final List<int> values;
  final ValueChanged<List<int>> onChanged;
  final ReorderCallback onReorder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final sum = WheelWeights.total(values);
    return ReorderableListView.builder(
      padding: EdgeInsets.zero,
      buildDefaultDragHandles: false,
      itemCount: values.length,
      onReorder: onReorder,
      proxyDecorator: (child, index, animation) => Material(
        color: colors.canvas,
        elevation: 3,
        borderRadius: BorderRadius.circular(12),
        child: child,
      ),
      itemBuilder: (context, i) => DecoratedBox(
        key: rowKeys[i],
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.divider)),
        ),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: i,
              child: Semantics(
                label: '${labels[i]} 순서 변경',
                child: SizedBox(
                  width: 40,
                  height: 48,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(
                      Icons.drag_handle_rounded,
                      color: colors.subtext,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _MultiplierRow(
                label: labels[i]!,
                value: values[i],
                percent: WheelWeights.percent(values[i], sum),
                decrease: values[i] > 1
                    ? () => onChanged([...values]..[i] -= 1)
                    : null,
                increase: () => onChanged([...values]..[i] += 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MultiplierRow extends ConsumerWidget {
  const _MultiplierRow({
    required this.label,
    required this.value,
    required this.percent,
    required this.decrease,
    required this.increase,
  });
  final String label;
  final int value;
  final String percent;
  final VoidCallback? decrease;
  final VoidCallback? increase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final style = theme.typo.quizTitle.copyWith(fontSize: 16);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final name = Text(label, style: style);
    final probability = Text(
      percent,
      style: theme.typo.quizSubtitle.copyWith(
        fontSize: 15,
        color: colors.primary,
      ),
      textAlign: TextAlign.end,
    );
    final stepper = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: '$label 배수 줄이기',
          onPressed: decrease,
          icon: const Icon(Icons.remove_rounded, size: 21),
        ),
        SizedBox(
          width: 48 * scale,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Semantics(
              label: '$label $value배',
              excludeSemantics: true,
              child: Text(
                '×$value',
                style: style.copyWith(
                  color: value > 1 ? colors.primary : colors.ink,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: '$label 배수 늘리기',
          onPressed: increase,
          icon: const Icon(Icons.add_rounded, size: 21),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 90 + 170 * scale) {
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: name),
                    probability,
                  ],
                ),
                stepper,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: name),
              stepper,
              SizedBox(width: 65 * scale, child: probability),
            ],
          );
        },
      ),
    );
  }
}
