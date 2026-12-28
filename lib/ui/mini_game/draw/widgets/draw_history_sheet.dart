import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_reset_dialog.dart';

class DrawHistorySheet extends ConsumerWidget {
  const DrawHistorySheet({
    super.key,
    required this.state,
    this.onClose,
  });
  final VoidCallback? onClose;
  final DrawState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final inline = onClose != null;
    final close = onClose ?? () => Navigator.pop(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: inline
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                horizontal: theme.layout.pagePadding,
                vertical: 12,
              ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '추첨 내역',
                    style: theme.typo.headline6.copyWith(
                      color: theme.color.ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '닫기',
                  onPressed: close,
                  icon: Icon(Icons.close, color: theme.color.ink),
                ),
              ],
            ),
            Flexible(
              fit: inline ? FlexFit.tight : FlexFit.loose,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: inline
                      ? double.infinity
                      : MediaQuery.sizeOf(context).height * .48,
                ),
                child: ListView.builder(
                  shrinkWrap: !inline,
                  itemCount: state.history.length,
                  itemBuilder: (context, i) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(
                      '${i + 1}번째',
                      style: theme.typo.quizSubtitle,
                    ),
                    title: Text(
                      state.display(state.history[i]),
                      style: theme.typo.quizTitle,
                    ),
                  ),
                ),
              ),
            ),
            if (inline) SizedBox(height: theme.layout.gap),
            PrimaryButton(
              label: '내역 초기화',
              backgroundColor: theme.color.ink,
              onPressed: () async {
                // 회전하면 내역 패널은 사라질 수 있지만 게임의 ViewModel은 유지된다.
                final model = ref.read(
                  drawViewModelProvider(DrawGame.balls).notifier,
                );
                if (!await confirmDrawReset(context, theme)) return;
                model.reset();
                if (context.mounted) close();
              },
            ),
          ],
        ),
      ),
    );
  }
}
