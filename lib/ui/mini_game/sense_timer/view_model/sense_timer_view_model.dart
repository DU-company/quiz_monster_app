import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_start_statistics_provider.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/view_model/sense_timer_state.dart';
import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';

final senseTimerViewModelProvider = NotifierProvider.autoDispose(
  SenseTimerViewModel.new,
);

class SenseTimerViewModel extends Notifier<SenseTimerState> {
  final _held = <int>{};
  final _watch = gameStopwatch();
  Duration? _start;
  bool _active = true;

  @override
  SenseTimerState build() {
    ref.onDispose(_watch.stop);
    return const SenseTimerState(target: Duration(seconds: 5));
  }

  void setTarget(Duration target) {
    if (state.phase != SenseTimerPhase.ready ||
        target < const Duration(seconds: 3) ||
        target > const Duration(seconds: 30)) {
      return;
    }
    state = SenseTimerState(target: target);
  }

  Duration get elapsed => _watch.elapsed;

  void hold(int pointer) => _held.add(pointer);
  void release(int pointer) => _held.remove(pointer);

  void setActive(bool active) {
    _active = active;
    if (active) return;
    _held.clear();
    if (state.measuring) _interrupt();
  }

  void _interrupt() {
    _watch.stop();
    _start = null;
    state = SenseTimerState(
      target: state.target,
      records: state.records,
      phase: SenseTimerPhase.interrupted,
    );
  }

  void press(
    SenseTimerState displayed, {
    int? pointer,
    Duration? timeStamp,
  }) {
    // 첫 손을 떼기 전 추가 터치와, 새 화면을 그리기 전 중복 입력은 무시한다.
    if (!_active ||
        state.isComplete ||
        !identical(displayed, state)) {
      return;
    }
    if (pointer != null && !_held.add(pointer)) return;
    if (_held.length > (pointer == null ? 0 : 1)) return;
    if (!state.measuring) {
      _start = timeStamp;
      _watch
        ..reset()
        ..start();
      state = SenseTimerState(
        target: state.target,
        records: state.records,
        phase: SenseTimerPhase.measuring,
      );
      if (displayed.phase == SenseTimerPhase.ready) {
        ref
            .read(quizStartStatisticsProvider.notifier)
            .recordMiniGameStart(MiniGameKey.senseTimer);
      }
      return;
    }

    _watch.stop();
    final start = _start;
    _start = null;
    // 두 터치의 원본 시각을 뺀다. 접근성 입력 등 시각이 없을 때만
    // 두 콜백 사이의 단조 시계 값을 사용하고, 서로 다른 시계는 섞지 않는다.
    final duration =
        start != null &&
            timeStamp != null &&
            (start != Duration.zero || timeStamp != Duration.zero)
        ? timeStamp - start
        : elapsed;
    if (duration <= Duration.zero) return _interrupt();
    state = SenseTimerState(
      target: state.target,
      records: List.unmodifiable([...state.records, duration]),
      phase: SenseTimerPhase.recorded,
    );
  }

  void resetScreen() {
    if (state.isComplete) {
      state = SenseTimerState(target: state.target);
    }
  }
}
