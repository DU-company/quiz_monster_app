import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

class LevelButton extends ConsumerWidget {
  const LevelButton({
    super.key,
    required this.level,
    required this.onLevelChanged,
  });

  final int? level;
  final ValueChanged<int?> onLevelChanged;
  static const _icons = ['random', 'easy', 'normal', 'hard'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final compact = MediaQuery.sizeOf(context).height < 650;
    return Column(
      children: List.generate(_icons.length, (index) {
        final value = index == 0 ? null : index;
        final selected = level == value;
        return Padding(
          padding: EdgeInsets.only(
            top: index == 0
                ? 0
                : compact
                ? 6
                : 12,
          ),
          child: Semantics(
            selected: selected,
            inMutuallyExclusiveGroup: true,
            child: OutlinedButton(
              onPressed: () => onLevelChanged(value),
              style: OutlinedButton.styleFrom(
                minimumSize: Size.fromHeight(compact ? 50 : 72),
                padding: EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: compact ? 5 : 10,
                ),
                foregroundColor: selected
                    ? colors.primary
                    : colors.ink,
                backgroundColor: selected
                    ? colors.primary.withValues(alpha: .045)
                    : colors.canvas,
                side: BorderSide(
                  color: selected ? colors.primary : colors.divider,
                  width: selected ? 2 : 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    theme.layout.buttonRadius,
                  ),
                ),
              ),
              child: Row(
                children: [
                  SvgPicture.asset(
                    'assets/icons/level/${_icons[index]}.svg',
                    width: 28,
                    height: 28,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      levelLabel(value),
                      style: theme.typo.quizTitle.copyWith(
                        color: selected ? colors.primary : colors.ink,
                      ),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected
                        ? colors.primary
                        : colors.inactive,
                    size: 26,
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}
