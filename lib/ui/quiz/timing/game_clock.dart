import 'dart:async';

import 'package:clock/clock.dart';

// 기기에서는 시스템 시각 변경에 영향받지 않고 테스트에서는 가상 시간을 따른다.
Stopwatch gameStopwatch() =>
    identical(clock, const Clock()) ? Stopwatch() : clock.stopwatch();

/// 게임이 보이는 동안만 경과 시간을 누적하고 다음 경계에서 한 번 깨운다.
class GameClock {
  final _watch = gameStopwatch();
  Timer? _timer;
  Duration? _deadline;
  void Function()? _callback;
  bool _active = true;
  bool _started = false;

  Duration get elapsed => _watch.elapsed;
  bool get isRunning => _watch.isRunning;

  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    if (active && _started) {
      start();
    } else {
      _watch.stop();
      _timer?.cancel();
    }
  }

  void start() {
    _started = true;
    if (!_active || isRunning) return;
    _watch.start();
    _schedule();
  }

  void at(Duration deadline, void Function() callback) {
    _deadline = deadline;
    _callback = callback;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final deadline = _deadline;
    if (!isRunning || deadline == null) return;
    final left = deadline - elapsed;
    // Timer가 밀리초 아래를 버려 같은 경계를 반복 호출하지 않도록 올림한다.
    final ms = left.isNegative
        ? 0
        : (left.inMicroseconds + 999) ~/ 1000;
    _timer = Timer(Duration(milliseconds: ms), () {
      if (elapsed < deadline) {
        _schedule();
        return;
      }
      final callback = _callback;
      _callback = null;
      _deadline = null;
      callback?.call();
    });
  }

  void stop() {
    _started = false;
    _watch.stop();
    _timer?.cancel();
    _deadline = null;
    _callback = null;
  }

  void reset() {
    stop();
    _watch.reset();
  }
}
