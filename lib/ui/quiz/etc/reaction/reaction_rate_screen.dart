import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/quiz/etc/measurement/measurement_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_measurement.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/reaction_average_box.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/reaction_circle.dart';

class ReactionRateScreen extends ConsumerWidget {
  const ReactionRateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(reactionViewModelProvider);
    final vm = ref.read(reactionViewModelProvider.notifier);
    return MeasurementScreen(
      type: QuizType.reaction,
      defaultTitle: '반응속도 테스트',
      step: state.currentStep,
      rounds: ReactionMeasurement.rounds,
      isComplete: state.isComplete,
      onActive: vm.setActive,
      onHold: vm.hold,
      onRelease: vm.release,
      onReplay: vm.resetScreen,
      // 실제 신호 프레임과 첫 입력 콜백을 동일한 GameClock으로 잰다.
      onPresented: state.phase == ReactionPhase.signalRequested
          ? () => vm.signalPresented(state.attempt)
          : null,
      resultBuilder: (title, onClose) => ReactionAverageBox(
        title: title,
        state: state,
        onClose: onClose,
      ),
      child: ReactionCircle(
        state: state,
        onDown: vm.pointerDown,
        onNext: vm.onTapNext,
      ),
    );
  }
}
