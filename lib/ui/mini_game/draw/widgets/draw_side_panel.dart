import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_controls.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_editor_sheet.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_history_sheet.dart';

enum _Panel { entries, edit, history }

class DrawSidePanel extends ConsumerStatefulWidget {
  const DrawSidePanel({
    super.key,
    required this.game,
    required this.state,
    required this.onStart,
    required this.action,
  });
  final DrawGame game;
  final DrawState state;
  final VoidCallback onStart;
  final Widget action;

  @override
  ConsumerState<DrawSidePanel> createState() => _DrawSidePanelState();
}

class _DrawSidePanelState extends ConsumerState<DrawSidePanel> {
  late _Panel _panel = widget.state.entries.isEmpty
      ? _Panel.edit
      : _Panel.entries;

  @override
  Widget build(BuildContext context) {
    // 키보드가 올라와도 입력 위젯과 포커스를 유지하고 공간이 부족할 때만 스크롤한다.
    return LayoutBuilder(
      builder: (_, box) => SingleChildScrollView(
        primary: false,
        child: SizedBox(
          height: box.maxHeight.clamp(310.0, double.infinity),
          child: _content(),
        ),
      ),
    );
  }

  Widget _content() {
    final game = widget.game;
    final state = widget.state;
    final wheel = game == DrawGame.wheel;
    final running = state.phase == DrawPhase.running;
    if (_panel == _Panel.history) {
      return DrawHistorySheet(
        state: state,
        onClose: (reset) {
          if (reset) {
            ref.read(drawViewModelProvider(game).notifier).reset();
          }
          setState(() => _panel = _Panel.entries);
        },
      );
    }
    if (wheel || _panel == _Panel.edit) {
      return ExcludeFocus(
        excluding: running,
        child: IgnorePointer(
          ignoring: running,
          child: DrawEditorSheet(
            game: game,
            inlineAction: wheel
                ? PrimaryButton(
                    label: '돌림판 돌리기',
                    onPressed: running || state.entries.isEmpty
                        ? null
                        : widget.onStart,
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('돌림판 돌리기'),
                    ),
                  )
                : PrimaryButton(
                    label: '완료',
                    onPressed: () =>
                        setState(() => _panel = _Panel.entries),
                  ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: DrawControls(
            game: game,
            state: state,
            onEdit: () => setState(() => _panel = _Panel.edit),
            onHistory: () => setState(() => _panel = _Panel.history),
          ),
        ),
        const SizedBox(height: 12),
        if (state.entries.isEmpty)
          PrimaryButton(
            label: '이름 입력',
            onPressed: () => setState(() => _panel = _Panel.edit),
          )
        else
          widget.action,
      ],
    );
  }
}
