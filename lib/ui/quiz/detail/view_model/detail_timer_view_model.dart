import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';

typedef DetailTimerKey = ({int? roundId, bool waitForImage});

final detailTimerViewModelProvider = NotifierProvider.autoDispose
    .family(
      (DetailTimerKey key) => DetailTimerViewModel(key.waitForImage),
    );

class DetailTimerViewModel extends Notifier<int> {
  DetailTimerViewModel(this.waitForImage);

  final bool waitForImage;
  final _clock = GameClock();
  late Duration _limit;

  bool get isRunning => _clock.isRunning;
  Duration get remaining {
    final left = _limit - _clock.elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  double get progress => _limit == Duration.zero
      ? 0
      : 1 - remaining.inMicroseconds / _limit.inMicroseconds;

  @override
  int build() {
    ref.onDispose(stopTimer);
    _limit = ref.read(timeViewModelProvider);
    if (!waitForImage && _limit > Duration.zero) {
      _clock.start();
      _clock.at(const Duration(seconds: 1), _tick);
    }
    return _limit.inSeconds;
  }

  int resetTimer() {
    _clock.reset();
    _limit = ref.read(timeViewModelProvider);
    return state = _limit.inSeconds;
  }

  int restartTimer() {
    resetTimer();
    startTimer();
    return state;
  }

  void startTimer() {
    if (isRunning || state <= 0) return;
    _clock.start();
    _schedule(state);
  }

  void _schedule(int seconds) {
    _clock.at(_limit - Duration(seconds: seconds - 1), _tick);
  }

  void _tick() {
    // 1초 콜백이 지연돼도 실제로 경과한 초만큼 한 번에 반영한다.
    final seconds = _limit.inSeconds - _clock.elapsed.inSeconds;
    if (seconds <= 0) {
      stopTimer();
      state = 0;
      return;
    }
    _schedule(seconds);
    state = seconds;
  }

  void setActive(bool active) => _clock.setActive(active);
  void stopTimer() => _clock.stop();
}
