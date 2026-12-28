enum SenseTimerPhase { ready, measuring, recorded, interrupted }

class SenseTimerState {
  const SenseTimerState({
    required this.target,
    this.phase = SenseTimerPhase.ready,
    this.records = const [],
  });

  static const rounds = 5;
  final Duration target;
  final SenseTimerPhase phase;
  final List<Duration> records;

  bool get measuring => phase == SenseTimerPhase.measuring;
  bool get isComplete => records.length == rounds;
  int get step => phase == SenseTimerPhase.recorded
      ? records.length
      : records.length + 1;

  static String seconds(Duration time) =>
      _display(time.inMicroseconds);

  static String _display(num micros) =>
      ((micros / 10000).round() / 100).toStringAsFixed(2);

  List<String> get labels => records.map(seconds).toList();

  // 표시는 소수 둘째 자리까지, 순위와 평균은 실제 측정값으로 계산한다.
  int _error(Duration record) =>
      (target - record).inMicroseconds.abs();

  int get bestIndex {
    var best = 0;
    for (var i = 1; i < records.length; i++) {
      if (_error(records[i]) < _error(records[best])) best = i;
    }
    return best;
  }

  String get averageError {
    final total = records.fold(
      0,
      (sum, record) => sum + _error(record),
    );
    return records.isEmpty
        ? '0.00'
        : _display(total / records.length);
  }
}
