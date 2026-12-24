import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';

class SettingStepper extends ConsumerWidget {
  const SettingStepper({
    super.key,
    required this.label,
    required this.value,
    required this.display,
    required this.minimum,
    required this.maximum,
    required this.onChanged,
    this.step = 1,
    this.compact = false,
    this.semanticValue,
  });

  final String label;
  final int value;
  final Widget display;
  final int minimum;
  final int maximum;
  final int step;
  final ValueChanged<int> onChanged;
  final bool compact;
  final String? semanticValue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    Widget button(bool add) {
      final next = (value + (add ? step : -step)).clamp(
        minimum,
        maximum,
      );
      return IconButton(
        tooltip: '$label ${add ? "늘리기" : "줄이기"}',
        onPressed: next == value ? null : () => onChanged(next),
        style: IconButton.styleFrom(
          foregroundColor: colors.ink,
          disabledForegroundColor: colors.inactive,
          backgroundColor: colors.mutedSurface,
          disabledBackgroundColor: colors.mutedSurface,
          minimumSize: Size.square(
            compact ? theme.layout.touchTarget : 50,
          ),
          shape: compact
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                )
              : const CircleBorder(),
        ),
        icon: Icon(
          add ? Icons.add_rounded : Icons.remove_rounded,
          size: compact ? 22 : 26,
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        button(false),
        if (!compact) const SizedBox(width: 16),
        Flexible(
          fit: compact ? FlexFit.tight : FlexFit.loose,
          child: Semantics(
            liveRegion: true,
            label: label,
            value: semanticValue,
            excludeSemantics: semanticValue != null,
            child: FittedBox(fit: BoxFit.scaleDown, child: display),
          ),
        ),
        if (!compact) const SizedBox(width: 16),
        button(true),
      ],
    );
  }
}

class PresetSelector extends ConsumerWidget {
  const PresetSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final Map<int, String> options;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    return Row(
      spacing: 8,
      children: [
        for (final option in options.entries)
          Expanded(
            child: Semantics(
              selected: option.key == value,
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: option.key == value
                      ? colors.ink
                      : colors.mutedSurface,
                  foregroundColor: option.key == value
                      ? colors.canvas
                      : colors.ink,
                  minimumSize: Size(0, theme.layout.touchTarget),
                  textStyle: theme.typo.quizTitle.copyWith(
                    fontSize: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      theme.layout.buttonRadius,
                    ),
                  ),
                ),
                onPressed: () => onChanged(option.key),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(option.value),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
