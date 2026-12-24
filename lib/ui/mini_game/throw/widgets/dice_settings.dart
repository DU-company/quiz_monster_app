import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_view_model.dart';

class DiceSettings extends ConsumerWidget {
  const DiceSettings({super.key, required this.state});
  final ThrowState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final model = ref.read(
      throwViewModelProvider(ThrowGame.dice).notifier,
    );
    final enabled = state.phase != ThrowPhase.rolling;
    final count = state.faces.length;
    final style = theme.typo.quizTitle.copyWith(fontSize: 16);
    Widget step(int delta) {
      final next = count + delta;
      return IconButton(
        tooltip: delta < 0 ? '주사위 줄이기' : '주사위 늘리기',
        style: IconButton.styleFrom(
          backgroundColor: colors.canvas,
          foregroundColor: colors.ink,
          disabledForegroundColor: colors.inactive,
          side: BorderSide(color: colors.divider),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          minimumSize: Size.square(theme.layout.touchTarget),
        ),
        onPressed: enabled && next >= 1 && next <= 6
            ? () => model.setCount(next)
            : null,
        icon: Icon(delta < 0 ? Icons.remove : Icons.add, size: 20),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: colors.mutedSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        spacing: 6,
        children: [
          Text('주사위 개수', style: style),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              step(-1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('$count개', style: theme.typo.quizTitle),
              ),
              step(1),
            ],
          ),
        ],
      ),
    );
  }
}
