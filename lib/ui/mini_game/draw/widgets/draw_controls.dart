import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_history_sheet.dart';

class DrawControls extends ConsumerWidget {
  const DrawControls({
    super.key,
    required this.game,
    required this.state,
    required this.onEdit,
    this.onHistory,
  });
  final DrawGame game;
  final DrawState state;
  final VoidCallback onEdit;
  final VoidCallback? onHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final ready = state.phase != DrawPhase.running;
    final wheel = game == DrawGame.wheel;
    final title = theme.typo.quizTitle.copyWith(fontSize: 16);
    final small = theme.typo.quizSubtitle;
    final radius = BorderRadius.circular(theme.layout.buttonRadius);

    Widget bar({required Widget child, required VoidCallback onTap}) {
      final body = Container(
        constraints: const BoxConstraints(minHeight: 56),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 5,
        ),
        child: child,
      );
      return Material(
        color: colors.mutedSurface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: ready ? onTap : null,
          child: body,
        ),
      );
    }

    Widget arrow(String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: small, maxLines: 1),
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: colors.subtext),
      ],
    );

    final entries = bar(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      wheel
                          ? '항목 ${state.entries.length}개'
                          : '참여자 ${state.entries.length}명',
                      style: title,
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.labels.entries
                        .map((entry) {
                          final value = wheel
                              ? state.multipliers[entry.key]
                              : 1;
                          return value == 1
                              ? entry.value
                              : '${entry.value} ×$value';
                        })
                        .join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            arrow(wheel ? '편집' : '이름 편집'),
          ],
        ),
      ),
    );
    if (wheel) return entries;

    Future<void> showHistory() async {
      final reset = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: colors.canvas,
        builder: (_) => DrawHistorySheet(state: state),
      );
      if (context.mounted && reset == true) {
        ref.read(drawViewModelProvider(game).notifier).reset();
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onHistory == null)
          entries
        else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  '참여자 ${state.entries.length}명',
                  style: theme.typo.headline6.copyWith(
                    color: colors.ink,
                  ),
                ),
              ),
              TextButton(
                onPressed: ready ? onEdit : null,
                style: TextButton.styleFrom(
                  foregroundColor: colors.ink,
                ),
                child: arrow('이름 편집'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              primary: false,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in state.candidates)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        color: colors.mutedSurface,
                        borderRadius: radius,
                      ),
                      child: Text(state.display(id), style: title),
                    ),
                ],
              ),
            ),
          ),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '남은 공 ${state.candidates.length}개',
                    style: small,
                    maxLines: 1,
                  ),
                ),
              ),
              if (state.history.isNotEmpty)
                Flexible(
                  child: TextButton(
                    onPressed: ready
                        ? (onHistory ?? showHistory)
                        : null,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                      ),
                      foregroundColor: colors.ink,
                    ),
                    child: arrow('추첨 내역 ${state.history.length}개'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
