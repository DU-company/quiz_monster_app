import 'dart:math';
import 'dart:ui';

import 'package:quiz_monster/ui/quiz/etc/fly/fly_field.dart';

const flyQuestionsPerRound = 5;

class FlyState {
  FlyState(this.flyCount, this._random);

  final int flyCount;
  final Random _random;
  FlyField? _field;
  Duration _lastFrame = Duration.zero;
  int _wingMicros = 0;

  // 시안의 편도 75ms 날갯짓. 정지·복귀 시 마지막 날개 각도를 유지한다.
  double wingBeat(int id) {
    const halfCycle = 75000;
    final phase = (_wingMicros + id * 37001) % (2 * halfCycle);
    return 1 - (phase - halfCycle).abs() / halfCycle;
  }

  FlyField layout(Size size) {
    final field = _field ??= FlyField(
      count: flyCount,
      size: size,
      random: _random,
    );
    field.resize(size);
    return field;
  }

  // 프레임 예약과 그리기 사이에 만료·정답·일시정지가 들어오면
  // 그리지 않은 이동량을 버리고 마지막으로 본 위치를 유지한다.
  void paintFrame(Duration? elapsed) {
    if (elapsed != null) {
      final delta = elapsed - _lastFrame;
      _field!.advance(delta);
      _wingMicros += delta.inMicroseconds;
    }
    _lastFrame = elapsed ?? Duration.zero;
  }
}
