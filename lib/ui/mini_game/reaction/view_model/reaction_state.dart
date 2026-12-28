import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_measurement.dart';

/// 화면에는 반올림한 값만 전달하고 원본 기록은 측정기가 보관한다.
class ReactionState {
  ReactionState.from(ReactionMeasurement game)
    : phase = game.phase,
      attempt = game.attempt,
      currentStep = game.step,
      resultList = List.unmodifiable(
        game.records.map(ReactionMeasurement.milliseconds),
      ),
      averageMs = game.averageMs,
      bestMs = game.bestMs;

  final ReactionPhase phase;
  final int attempt;
  final int currentStep;
  final List<int> resultList;
  final int? averageMs;
  final int? bestMs;

  bool get isComplete => phase == ReactionPhase.complete;
  bool get isGreen =>
      phase == ReactionPhase.signalRequested ||
      phase == ReactionPhase.measuring;
  bool get canRetry =>
      phase == ReactionPhase.falseStart ||
      phase == ReactionPhase.invalidTime;
}
