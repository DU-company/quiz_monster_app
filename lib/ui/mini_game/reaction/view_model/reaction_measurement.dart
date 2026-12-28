import 'dart:math';

import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';

enum ReactionPhase {
  idle,
  paused,
  waitingForRelease,
  waiting,
  signalRequested,
  measuring,
  falseStart,
  invalidTime,
  recorded,
  complete,
}

/// 첫 표시 프레임과 포인터 시각이 같은 단조 시간축임을 확인한 기기에서만
/// aligned를 사용한다. 기본값은 두 콜백에 진입한 시각을 같은 시계로 잰다.
enum ReactionTiming { callbackEstimate, aligned }

/// 타이머는 신호를 요청만 한다. 화면은 요청 당시의 [attempt]를 캡처한 뒤
/// 초록 신호를 처음 그린 프레임에서 [signalPresented]를 호출한다.
class ReactionMeasurement {
  ReactionMeasurement({
    required this.onChanged,
    this.timing = ReactionTiming.callbackEstimate,
    Random? random,
  }) : _random = random ?? Random();

  static const rounds = 5;
  final void Function() onChanged;
  final ReactionTiming timing;
  final Random _random;
  final _clock = GameClock();
  final _pointers = <int>{};
  var _active = true;
  var _disposed = false;
  var _attempt = 0;
  var _phase = ReactionPhase.idle;
  Duration? _signalAt;
  List<Duration> _records = const [];

  int get attempt => _attempt;
  ReactionPhase get phase => _phase;
  List<Duration> get records => _records;
  int get step => switch (_phase) {
    ReactionPhase.recorded ||
    ReactionPhase.complete => _records.length,
    _ => _records.length + 1,
  };

  static int milliseconds(Duration value) =>
      (value.inMicroseconds / Duration.microsecondsPerMillisecond)
          .round();

  int? get averageMs {
    if (_records.isEmpty) return null;
    final total = _records.fold(
      0,
      (sum, d) => sum + d.inMicroseconds,
    );
    return (total /
            (_records.length * Duration.microsecondsPerMillisecond))
        .round();
  }

  int? get bestMs => _records.isEmpty
      ? null
      : milliseconds(_records.reduce((a, b) => a < b ? a : b));

  void _change(ReactionPhase next) {
    _phase = next;
    onChanged();
  }

  /// 첫 시작, 다음 회차 또는 무효 입력 후 같은 회차를 준비한다.
  void next() {
    switch (_phase) {
      case ReactionPhase.idle:
      case ReactionPhase.falseStart:
      case ReactionPhase.invalidTime:
      case ReactionPhase.recorded:
        _prepare();
      default:
        return;
    }
  }

  void restart() {
    if (_disposed) return;
    _records = const [];
    _prepare();
  }

  void _prepare() {
    if (_disposed) return;
    _clock.reset();
    _signalAt = null;
    if (!_active) return _change(ReactionPhase.paused);
    if (_pointers.isNotEmpty) {
      return _change(ReactionPhase.waitingForRelease);
    }
    final current = ++_attempt;
    final delay = Duration(
      milliseconds: 2000 + _random.nextInt(2000),
    );
    _clock.start();
    _clock.at(delay, () {
      if (current == _attempt && _phase == ReactionPhase.waiting) {
        _change(ReactionPhase.signalRequested);
      }
    });
    _change(ReactionPhase.waiting);
  }

  Duration? _stamp(Duration? alignedTime) =>
      timing == ReactionTiming.aligned ? alignedTime : _clock.elapsed;

  void signalPresented(int attempt, {Duration? alignedTime}) {
    final at = _stamp(alignedTime);
    if (_disposed ||
        attempt != _attempt ||
        _phase != ReactionPhase.signalRequested) {
      return;
    }
    if (at == null || at.isNegative) {
      _clock.stop();
      return _change(ReactionPhase.invalidTime);
    }
    _signalAt = at;
    _change(ReactionPhase.measuring);
  }

  void pointerDown(int pointer, {Duration? alignedTime}) {
    final at = _stamp(alignedTime);
    if (_disposed ||
        !_pointers.add(pointer) ||
        _pointers.length > 1) {
      return;
    }
    if (_phase == ReactionPhase.waiting ||
        _phase == ReactionPhase.signalRequested) {
      _clock.stop();
      return _change(ReactionPhase.falseStart);
    }
    if (_phase != ReactionPhase.measuring) return;
    _clock.stop();
    final start = _signalAt!;
    if (at == null || at < start) {
      return _change(ReactionPhase.invalidTime);
    }
    _records = List.unmodifiable([..._records, at - start]);
    _change(
      _records.length == rounds
          ? ReactionPhase.complete
          : ReactionPhase.recorded,
    );
  }

  /// 측정 영역 밖에 닿은 손도 모두 떨어져야 새 대기를 시작한다.
  /// 안쪽 Listener에서 이미 처리한 포인터는 중복으로 받지 않는다.
  void hold(int pointer) {
    if (_disposed || !_pointers.add(pointer)) return;
    if (_phase == ReactionPhase.waiting ||
        _phase == ReactionPhase.signalRequested ||
        _phase == ReactionPhase.measuring) {
      _prepare();
    }
  }

  /// pointerUp과 pointerCancel 양쪽에서 호출한다.
  void release(int pointer) {
    if (_pointers.remove(pointer) &&
        _pointers.isEmpty &&
        _phase == ReactionPhase.waitingForRelease) {
      _prepare();
    }
  }

  void setActive(bool active) {
    if (_disposed || _active == active) return;
    _active = active;
    if (active) {
      if (_phase == ReactionPhase.paused) _prepare();
      return;
    }
    switch (_phase) {
      case ReactionPhase.waitingForRelease:
      case ReactionPhase.waiting:
      case ReactionPhase.signalRequested:
      case ReactionPhase.measuring:
        _clock.stop();
        _change(ReactionPhase.paused);
      default:
        return;
    }
  }

  void dispose() {
    _disposed = true;
    _clock.stop();
    _pointers.clear();
  }
}
