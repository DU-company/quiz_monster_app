// 확률은 표시할 때만 반올림한다. 추첨과 칸 각도는 같은 정수 배수를 쓴다.
abstract final class WheelWeights {
  static int total(List<int> values) =>
      values.fold(0, (a, b) => a + b);

  static bool valid(List<int> values, int count) =>
      values.length == count && values.every((v) => v > 0);

  static String percent(int value, int sum) {
    final tenths = (value * 1000 / sum).round();
    if (tenths == 0) return '<0.1%';
    if (tenths == 1000 && value < sum) return '>99.9%';
    return tenths % 10 == 0
        ? '${tenths ~/ 10}%'
        : '${tenths ~/ 10}.${tenths % 10}%';
  }

  static int pick(List<int> values, int ticket) {
    for (final (i, value) in values.indexed) {
      if (ticket < value) return i;
      ticket -= value;
    }
    throw RangeError('배수 합계를 벗어난 추첨 값입니다.');
  }
}
