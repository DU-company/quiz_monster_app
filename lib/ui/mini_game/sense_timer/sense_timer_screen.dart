import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/mini_game/measurement/measurement_screen.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/view_model/sense_timer_state.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/view_model/sense_timer_view_model.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/widgets/sense_timer_game.dart';

class SenseTimerScreen extends ConsumerWidget {
  const SenseTimerScreen({super.key});
  static const routeName = 'sense-timer';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(senseTimerViewModelProvider);
    final vm = ref.read(senseTimerViewModelProvider.notifier);
    return MeasurementScreen(
      title: '감각 타이머',
      step: state.step,
      rounds: SenseTimerState.rounds,
      onActive: vm.setActive,
      onHold: vm.hold,
      onRelease: vm.release,
      child: SenseTimerGame(state: state, vm: vm),
    );
  }
}
