import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/quiz/etc/measurement/measurement_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/view_model/sense_timer_state.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/view_model/sense_timer_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/widgets/sense_timer_game.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/widgets/sense_timer_result.dart';

class SenseTimerScreen extends ConsumerWidget {
  const SenseTimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(senseTimerViewModelProvider);
    final vm = ref.read(senseTimerViewModelProvider.notifier);
    return MeasurementScreen(
      type: QuizType.senseTimer,
      defaultTitle: '감각 타이머',
      step: state.step,
      rounds: SenseTimerState.rounds,
      isComplete: state.isComplete,
      onActive: vm.setActive,
      onHold: vm.hold,
      onRelease: vm.release,
      onReplay: vm.resetScreen,
      resultBuilder: (title, onClose) => SenseTimerResult(
        title: title,
        state: state,
        onClose: onClose,
      ),
      child: SenseTimerGame(state: state, vm: vm),
    );
  }
}
