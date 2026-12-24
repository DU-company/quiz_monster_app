import 'dart:math' as math;

import 'package:quiz_monster/ui/mini_game/draw/view_model/wheel_weights.dart';

const _turn = math.pi * 2;

class WheelSector {
  const WheelSector(this.start, this.sweep);
  final double start;
  final double sweep;
  double get center => start + sweep / 2;
}

// 12시를 0으로 보고 시계 방향이 양수다. 칸과 돌기, 당첨 위치가 같은 각도표를 쓴다.
class WheelLayout {
  WheelLayout(List<int> multipliers) {
    final count = multipliers.length;
    if (count == 0) return;
    final total = WheelWeights.total(multipliers);
    double width(int i) => _turn * multipliers[i] / total;
    var start = -width(0) / 2;
    for (var i = 0; i < count; i++) {
      final sweep = width(i);
      sectors.add(WheelSector(start, sweep));
      // 넓은 칸에도 돌기를 두어 항목이 두 개일 때도 포인터가 계속 움직인다.
      final divisions = (sweep / (_turn / 8)).ceil();
      for (var j = 0; j < divisions; j++) {
        final angle = start + sweep * j / divisions;
        if (pegs.isEmpty || angle - pegs.last >= .065) {
          pegs.add(angle);
        }
      }
      start += sweep;
    }
    if (pegs.length > 1 && pegs.first + _turn - pegs.last < .065) {
      pegs.removeLast();
    }
  }
  final sectors = <WheelSector>[];
  final pegs = <double>[];
}

class WheelSpin {
  WheelSpin._(
    this.start,
    this.end,
    this.duration,
    this._recoil,
    WheelLayout layout,
  ) {
    // 돌기가 포인터를 지나는 시각을 미리 구해 프레임률과 무관하게 반동과 소리를 맞춘다.
    final travel = end + _recoil - start;
    for (final peg in layout.pegs) {
      var distance = (-peg - start) % _turn;
      if (distance < 1e-8) distance += _turn;
      for (; distance <= travel; distance += _turn) {
        var low = 0.0, high = 1.0;
        for (var i = 0; i < 22; i++) {
          final mid = (low + high) / 2;
          if (_progress(mid) * travel < distance) {
            low = mid;
          } else {
            high = mid;
          }
        }
        _hits.add(high * _rolling);
      }
    }
    if (_recoil > 0) _hits.add(_rolling);
    _hits.sort();
  }

  final double start;
  final double end;
  final Duration duration;
  final double _recoil;
  final _hits = <double>[];
  double get _rolling =>
      _recoil == 0 ? 1 : 1 - 240 / duration.inMilliseconds;

  factory WheelSpin({
    required math.Random random,
    required WheelLayout layout,
    required int winner,
    required double previousAngle,
  }) {
    final sector = layout.sectors[winner];
    final start = previousAngle % _turn;
    // 좁은 칸에서도 경계선과 포인터 끝 사이에 여유를 둔다.
    final margin = math.min(
      sector.sweep * .25,
      math.max(.024, sector.sweep * .025),
    );
    final nearEdge = random.nextBool();
    final edge = sector.sweep / 2 - margin;
    final offset =
        edge *
        (nearEdge
            ? .87 + .13 * random.nextDouble()
            : .87 * random.nextDouble());
    final outgoing = random.nextBool();
    final target = -sector.center + (outgoing ? offset : -offset);
    final end =
        start +
        (4 + random.nextInt(3)) * _turn +
        (target - start) % _turn;
    // 다음 돌기를 겨우 밀지 못하면 같은 칸 안에서만 살짝 되돌아온다.
    final gap = sector.sweep / 2 - offset;
    final recoil = outgoing && nearEdge && gap < .09
        ? math.max(0.0, gap - .006)
        : 0.0;
    return WheelSpin._(
      start,
      end,
      Duration(milliseconds: 4200 + random.nextInt(1601)),
      recoil,
      layout,
    );
  }

  // 각속도를 구간별로 적분한다. 가속·정속 이후 마찰을 두 단계로 줄여
  // 마지막 40% 동안에도 속도가 남고, 경계 부근에서 천천히 멈춘다.
  static double _progress(double t) {
    const up = .065, cruise = .32, coast = .60, slow = .22;
    const a = up / 2;
    const b = a + cruise - up;
    const c = b + (coast - cruise) * (1 + slow) / 2;
    const total = c + (1 - coast) * slow / 2;
    if (t < up) return t * t / (2 * up * total);
    if (t < cruise) return (a + t - up) / total;
    if (t < coast) {
      final s = t - cruise;
      return (b + s - (1 - slow) * s * s / (2 * (coast - cruise))) /
          total;
    }
    return 1 - slow * (1 - t) * (1 - t) / (2 * (1 - coast) * total);
  }

  double angleAt(double t) {
    if (t >= 1) return end;
    if (t <= _rolling) {
      return start +
          (end + _recoil - start) * _progress(t / _rolling);
    }
    final s = (t - _rolling) / (1 - _rolling);
    return end + _recoil * (1 - s) * (1 - s) * (1 + 2 * s);
  }

  int hitsAt(double t) {
    var low = 0, high = _hits.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (_hits[mid] <= t) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  double pointerAt(double t) {
    final n = hitsAt(t);
    if (n == 0 || t >= 1) return 0;
    final seconds =
        (t - _hits[n - 1]) * duration.inMilliseconds / 1000;
    if (seconds > .24) return 0;
    // 돌기에 밀린 뒤 스프링의 감쇠 진동으로 수직으로 돌아온다.
    return -.48 * math.exp(-20 * seconds) * math.sin(48 * seconds);
  }
}
