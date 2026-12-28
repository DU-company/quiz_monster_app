import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/mini_game/measurement/measurement_app_bar.dart';
import 'package:quiz_monster/ui/mini_game/mini_game_layout.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';

/// 측정 게임은 별도 경로를 열지 않고 같은 화면에서 결과와 재시작을 처리한다.
class MeasurementScreen extends StatefulWidget {
  const MeasurementScreen({
    super.key,
    required this.title,
    required this.step,
    required this.rounds,
    required this.onActive,
    required this.onHold,
    required this.onRelease,
    required this.child,
    this.onPresented,
  });

  final String title;
  final int step;
  final int rounds;
  final ValueChanged<bool> onActive;
  final ValueChanged<int> onHold;
  final ValueChanged<int> onRelease;
  final VoidCallback? onPresented;
  final Widget child;

  @override
  State<MeasurementScreen> createState() => _MeasurementScreenState();
}

class _MeasurementScreenState extends State<MeasurementScreen>
    with WidgetsBindingObserver, GameVisibility<MeasurementScreen> {
  bool _focused = true;

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.viewId != View.of(context).viewId) return;
    _focused = event.state == ViewFocusState.focused;
    onGameActivityChanged(gameActive);
  }

  @override
  void onGameActivityChanged(bool active) {
    void sync() {
      if (mounted) {
        widget.onActive(gameActive && _focused);
      }
    }

    // 경로 가림은 didChangeDependencies에서 통지되므로 빌드 중 쓰기를 피한다.
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => sync());
    } else {
      sync();
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPresented = widget.onPresented;
    if (onPresented != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && gameActive && _focused) onPresented();
      });
    }

    return MiniGameLayout(
      title: widget.title,
      hideAppBar: true,
      child: GameExitScope(
        onOpen: () => setExitDialogVisible(true),
        onCancel: () => setExitDialogVisible(false),
        onConfirm: () => returnToQuizHome(context),
        builder: (requestExit) => Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => widget.onHold(event.pointer),
          onPointerUp: (event) => widget.onRelease(event.pointer),
          onPointerCancel: (event) => widget.onRelease(event.pointer),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MeasurementAppBar(
                title: widget.title,
                onTapBack: requestExit,
                step: widget.step,
                rounds: widget.rounds,
              ),
              Expanded(child: widget.child),
            ],
          ),
        ),
      ),
    );
  }
}
