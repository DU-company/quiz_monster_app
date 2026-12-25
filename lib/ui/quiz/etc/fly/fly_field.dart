import 'dart:math' as math;
import 'dart:ui';

/// 새 문제를 시작할 때만 호출한다. 난이도별 양 끝값을 모두 포함한다.
int rollFlyCount(int? level, math.Random random) {
  final (min, max) = switch (level) {
    1 => (6, 12),
    2 => (8, 14),
    3 => (12, 18),
    _ => (6, 18),
  };
  return min + random.nextInt(max - min + 1);
}

class Fly {
  Fly._(this.id, this._center, this._heading, this._speed)
    : _velocity = Offset.fromDirection(_heading, _speed),
      _target = _heading;

  final int id;
  Offset _center;
  Offset _velocity;
  double _heading;
  double _target;
  double _speed;
  double _turnIn = 0;
  int? _number;
  Offset? _labelCenter;

  Offset get center => _center;
  Offset get velocity => _velocity;
  double get heading => _heading;
  int? get number => _number;
  Offset? get labelCenter => _labelCenter;
}

/// 한 문제의 놀이 영역. 화면은 타이머와 버튼을 뺀 크기와
/// 게임이 활성화된 동안의 프레임 간격만 전달한다.
class FlyField {
  FlyField({
    required int count,
    required Size size,
    required math.Random random,
  }) : assert(count > 0),
       assert(size.isFinite && !size.isEmpty),
       _random = random,
       _size = size {
    final (columns, diameter) = _grid(size, count);
    _diameter = diameter;
    final rows = (count / columns).ceil();
    final cells = List.generate(rows * columns, (i) => i)
      ..shuffle(random);
    final width = size.width / columns;
    final height = size.height / rows;
    double jitter(double side) =>
        (random.nextDouble() - .5) * (side - _diameter) * .8;
    flies = List.unmodifiable(
      List.generate(count, (id) {
        final cell = cells[id];
        final center = Offset(
          (cell % columns + .5) * width + jitter(width),
          (cell ~/ columns + .5) * height + jitter(height),
        );
        return Fly._(
          id,
          center,
          random.nextDouble() * 2 * math.pi,
          (.8 + random.nextDouble() * .8) * _diameter,
        );
      }),
    );
  }

  static (int, double) _grid(Size size, int count) {
    // 가장 작은 칸의 폭이 최대가 되는 격자를 골라 한 칸에 한 마리씩 놓는다.
    var columns = 1;
    var pitch = 0.0;
    for (var n = 1; n <= count; n++) {
      final side = math.min(
        size.width / n,
        size.height / (count / n).ceil(),
      );
      if (side > pitch) {
        columns = n;
        pitch = side;
      }
    }
    return (columns, math.min(64.0, pitch * .74));
  }

  final math.Random _random;
  late final List<Fly> flies;
  Size _size;
  late double _diameter;
  bool _stopped = false;
  int _pending = 0;

  /// 그림과 정답 번호를 함께 그릴 수 있는 원의 지름.
  double get diameter => _diameter;
  double get labelSize => _diameter * .4;
  bool get stopped => _stopped;
  bool get revealed => flies.first.number != null;

  /// 시간 만료는 위치만 고정한다. 이후 정답 확인 시 마지막 프레임을 그대로 사용한다.
  void stop() => _stopped = true;

  void reveal() {
    if (revealed) return;
    stop();
    final order = flies.toList()
      ..sort((a, b) {
        final byRow = a.center.dy.compareTo(b.center.dy);
        return byRow != 0
            ? byRow
            : a.center.dx.compareTo(b.center.dx);
      });
    for (final (index, fly) in order.indexed) {
      fly._number = index + 1;
    }
    _placeLabels();
  }

  // 파리는 마지막 위치에 둔다. 겹친 번호만 아래쪽 기준점에서 가까운 빈칸으로 옮긴다.
  void _placeLabels() {
    final placed = <Rect>[];
    final side = labelSize;
    final step = side * 1.1;
    final bounds = (Offset.zero & _size).deflate(side / 2);
    bool free(Offset p) => placed.every((r) => !r.contains(p));
    for (final fly in flies) {
      final anchor = fly.center.translate(0, _diameter * .3);
      var center = anchor;
      if (!free(anchor)) {
        var best = double.infinity;
        for (var y = bounds.top; y <= bounds.bottom; y += step) {
          for (var x = bounds.left; x <= bounds.right; x += step) {
            final candidate = Offset(x, y);
            final distance = (candidate - anchor).distanceSquared;
            if (distance < best && free(candidate)) {
              best = distance;
              center = candidate;
            }
          }
        }
      }
      fly._labelCenter = center;
      placed.add(Rect.fromCircle(center: center, radius: side));
    }
  }

  void resize(Size size) {
    if (!size.isFinite || size.isEmpty || size == _size) return;
    final sx = size.width / _size.width;
    final sy = size.height / _size.height;
    // 동일한 ID와 상대 위치, 정답 순서를 보존한다.
    // 겹친 개체 사이의 거리는 크기에 영향을 주지 않는다.
    var (_, diameter) = _grid(size, flies.length);
    for (final fly in flies) {
      final p = fly.center.scale(sx, sy);
      fly._center = p;
      diameter = math.min(
        diameter,
        2 * math.min(p.dx, size.width - p.dx),
      );
      diameter = math.min(
        diameter,
        2 * math.min(p.dy, size.height - p.dy),
      );
    }
    final scale = diameter / _diameter;
    for (final fly in flies) {
      fly._speed *= scale;
      fly._velocity *= scale;
    }
    _diameter = diameter;
    _size = size;
    if (revealed) _placeLabels();
  }

  static const _hz = 120;
  static const _dt = 1 / _hz;
  static final _velocityGain = 1 - math.exp(-6.5 * _dt);
  static final _headingGain = 1 - math.exp(-13 * _dt);

  void advance(Duration delta) {
    if (_stopped || delta <= Duration.zero) return;
    // 프레임이 밀려도 한 번에 50ms까지만 이동하고 작은 간격으로 나눠 계산한다.
    _pending += math.min(delta.inMicroseconds, 50000) * _hz;
    while (_pending >= Duration.microsecondsPerSecond) {
      _pending -= Duration.microsecondsPerSecond;
      for (final fly in flies) {
        _move(fly);
      }
    }
  }

  void _move(Fly fly) {
    fly._turnIn -= _dt;
    if (fly._turnIn <= 0) {
      fly._turnIn = .33 + _random.nextDouble() * 1.09;
      fly._target = fly.heading + (_random.nextDouble() - .5) * 4.5;
      fly._speed = (.65 + _random.nextDouble() * 1.35) * _diameter;
    }

    final pos = fly.center;
    final margin = _diameter * 1.1;
    double repel(double x, double end) =>
        (math.max(0.0, margin - x) -
            math.max(0.0, x - end + margin)) *
        6;
    // 벽에서만 방향을 바꾼다. 다른 파리와 교차해도 궤적을 유지한다.
    final target =
        Offset.fromDirection(fly._target, fly._speed) +
        Offset(
          repel(pos.dx, _size.width),
          repel(pos.dy, _size.height),
        );

    final v = Offset.lerp(fly.velocity, target, _velocityGain)!;
    final limit = _diameter * 2.2;
    fly._velocity = v.distanceSquared > limit * limit
        ? v * (limit / v.distance)
        : v;
    final turn = fly.velocity.direction - fly.heading;
    fly._heading +=
        math.atan2(math.sin(turn), math.cos(turn)) * _headingGain;

    final next = pos + fly.velocity * _dt;
    final radius = _diameter / 2;
    fly._center = Offset(
      next.dx.clamp(radius, _size.width - radius),
      next.dy.clamp(radius, _size.height - radius),
    );
  }
}
