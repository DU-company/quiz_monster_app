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

    Widget action(
      String label,
      IconData icon,
      VoidCallback onPressed,
    ) {
      return TextButton(
        onPressed: ready ? onPressed : null,
        style: TextButton.styleFrom(
          minimumSize: Size.square(theme.layout.touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          foregroundColor: colors.ink,
          disabledForegroundColor: colors.inactive,
          textStyle: small.copyWith(fontWeight: FontWeight.w600),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(icon, size: 18),
              Text(label, maxLines: 1),
            ],
          ),
        ),
      );
    }

    final edit = action(
      wheel ? '편집' : '이름 편집',
      Icons.edit_outlined,
      onEdit,
    );
    final summary = Text(
      wheel
          ? '항목 ${state.entries.length}개'
          : '남은 공 ${state.candidates.length}개',
      style: title,
      maxLines: 1,
      semanticsLabel: wheel
          ? null
          : '참여자 ${state.entries.length}명, 남은 공 ${state.candidates.length}개',
    );
    final inline = onHistory != null;
    final status = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: theme.layout.touchTarget,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            flex: 3,
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: summary,
            ),
          ),
          Flexible(
            flex: 7,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (state.history.isNotEmpty)
                  Flexible(
                    flex: 4,
                    child: action(
                      '추첨 내역 ${state.history.length}개',
                      Icons.history_rounded,
                      onHistory ?? showHistory,
                    ),
                  ),
                if (!inline) ...[
                  if (state.history.isNotEmpty)
                    SizedBox(
                      height: 14,
                      child: VerticalDivider(
                        width: 12,
                        color: colors.divider,
                      ),
                    ),
                  Flexible(flex: 3, child: edit),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (!inline) return status;

    // 가로 태블릿의 남은 명단은 별도 패널에서만 보여 준다.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
            edit,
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
        status,
      ],
    );
  }
}
