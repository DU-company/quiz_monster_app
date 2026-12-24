import 'dart:math' as math;
import 'dart:ui';

class MachineBall {
  MachineBall(this.id, this.x, this.y);

  final int id;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  double depth = 0;
  double get scale => 1 + depth * (depth < 0 ? .22 : .1);
  late Offset from;
  late Offset to;
  late double fromDepth;

  Offset get center => Offset(x, y);
}

/// 통의 중심을 원점으로 사용한다. 화면 크기는 그릴 때만 반영한다.
class BallField {
  BallField(List<int> ids, {required int capacity})
    : assert(ids.length <= capacity) {
    if (capacity == 0) {
      radius = 0;
      return;
    }
    // 남은 공이 줄어도 크기는 유지한다. 육각 격자에 놓은 뒤 섞는다.
    radius = capacity == 1
        ? 42.0
        : math.min(30.0, 84 / math.sqrt(capacity));

    do {
      _spots.clear();
      final pitch = radius * 2 + math.min(1.0, radius * .1);
      final limit = (wall / pitch * 1.16).ceil();
      for (var row = -limit; row <= limit; row++) {
        for (var col = -limit; col <= limit; col++) {
          final spot = Offset(
            (col + (row.isOdd ? .5 : 0)) * pitch,
            row * pitch * math.sqrt(.75),
          );
          if (spot.distance <= wall - radius - 1) _spots.add(spot);
        }
      }
      if (_spots.length < capacity) radius *= .95;
    } while (_spots.length < capacity);
    _spots.sort(
      (a, b) => a.distanceSquared.compareTo(b.distanceSquared),
    );
    for (var i = 0; i < ids.length; i++) {
      balls.add(MachineBall(ids[i], _spots[i].dx, _spots[i].dy));
    }
  }

  static const wall = 120.0;
  static const trayY = 160.0;
  // 120Hz 기준 2.85초까지 섞고 3.15초에 배출해 B안의 3.40초 착지음에 맞춘다.
  static const _hz = 120;
  static const ticks = 408;
  static const mixEnd = ticks - 66;
  static const gate = ticks - 30;
  static const duration = Duration(milliseconds: ticks * 1000 ~/ _hz);
  static const _dt = 1 / _hz;
  final balls = <MachineBall>[];
  late double radius;
  final _spots = <Offset>[];
  int _runId = 0;
  int _tick = 0;
  MachineBall? _selected;

  int? output;

  double get exitProgress =>
      ((_tick - gate) / (ticks - gate)).clamp(0.0, 1.0);

  void begin(int winner, int runId) {
    _tick = 0;
    _runId = runId;
    output = null;
    _selected = balls.firstWhere((ball) => ball.id == winner);
    for (var i = 0; i < balls.length; i++) {
      final ball = balls[i];
      final angle = 2.4 * i + 1.73 * runId;
      ball.vx = 410 * math.cos(angle);
      ball.vy = 440 * math.sin(angle);
    }
  }

  void settle(int? winner) {
    // 마지막 페인트와 완료 콜백 사이에 한 프레임이 빠져도 정확한 정착 좌표를 쓴다.
    if (_tick >= mixEnd && _tick < ticks) advance(1);
    balls.removeWhere((ball) => ball.id == winner);
    if (_tick > 0 && _tick < mixEnd) {
      for (final (i, ball) in balls.indexed) {
        ball
          ..x = _spots[i].dx
          ..y = _spots[i].dy
          ..depth = 0;
      }
    }
    output = winner;
    _tick = ticks;
    _selected = null;
  }

  void advance(double progress) {
    final end = (progress.clamp(0.0, 1.0) * ticks).round();
    while (_tick < end) {
      _tick++;
      if (_tick > mixEnd) {
        _arrive();
        continue;
      }
      final time = _tick * _dt;
      final ramp = ((_tick - 2) / 20).clamp(0.0, 1.0);
      for (final ball in balls) {
        final phase = ball.id * 1.8;
        ball.depth =
            ramp *
            math.sin(
              phase + _runId * 1.73 + time * (4 + (ball.id % 3)),
            );
        ball.vx += _dt * 720 * math.sin(time * 5 + phase);
        ball.vy += _dt * (210 + 640 * math.cos(time * 6 + phase));
        if (ball.y > wall * .53 && ball.vy > 0) {
          ball.vy = -405 + 100 * math.sin(phase + 4 * time);
        }
        final speed2 = ball.vx * ball.vx + ball.vy * ball.vy;
        final drag = math.min(
          .999,
          speed2 > 535 * 535 ? 535 / math.sqrt(speed2) : 1.0,
        );
        ball.vx *= drag;
        ball.vy *= drag;
        ball.x += _dt * ball.vx * ball.scale;
        ball.y += _dt * ball.vy * ball.scale;
      }
      _collide();
      if (_tick == mixEnd) _assignSpots();
    }
  }

  // 배출 직전 현재 위치에서 가장 가까운 비어 있는 자리를 한 개씩 배정한다.
  void _assignSpots() {
    final available = _spots.take(balls.length - 1).toList();
    for (final ball in balls) {
      ball.from = ball.center;
      ball.fromDepth = ball.depth;
      if (ball == _selected) {
        ball.to = Offset(0, wall - radius);
      } else {
        ball.to = available.reduce(
          (a, b) =>
              (a - ball.from).distanceSquared <
                  (b - ball.from).distanceSquared
              ? a
              : b,
        );
        available.remove(ball.to);
      }
    }
  }

  void _arrive() {
    for (final ball in balls) {
      final selected = ball == _selected;
      final t =
          (_tick - mixEnd) / ((selected ? gate : ticks) - mixEnd);
      final ease = t * t * (3 - 2 * t);
      final center = Offset.lerp(ball.from, ball.to, ease)!;
      ball.depth = ball.fromDepth * (1 - ease);
      if (selected) {
        // 출구로 가는 공은 앞으로 떠오르고 배출 시점에 원래 크기에 맞춘다.
        ball.depth += (1 - ball.depth) * math.sin(math.pi * t);
      }
      final limit = wall - radius * math.max(1.0, ball.scale);
      final point = center.distance > limit
          ? center * (limit / center.distance)
          : center;
      ball.x = point.dx;
      ball.y = point.dy;
    }
    if (_tick == gate) {
      output = _selected!.id;
      balls.remove(_selected);
      _selected = null;
    }
  }

  void _collide() {
    // 공이 많을 때는 x축에서 닿을 수 있는 쌍만 검사한다. 원본의 ID 순서는 유지한다.
    final sweep = balls.length > 32;
    final ordered = sweep ? balls.toList() : balls;
    for (var pass = 0; pass < 3; pass++) {
      if (sweep) ordered.sort((a, b) => a.x.compareTo(b.x));
      for (var i = 0; i < ordered.length; i++) {
        final a = ordered[i];
        for (var j = i + 1; j < ordered.length; j++) {
          final b = ordered[j];
          final dx = b.x - a.x;
          if (sweep && dx > radius * 2.2) break;
          // z축 간격이 큰 공은 서로의 앞뒤로 통과하고, 가까운 공만 튕긴다.
          final dz = (b.depth - a.depth) * radius * 1.65;
          final span = radius * (a.scale + b.scale);
          final projected2 = span * span - dz * dz;
          if (projected2 <= 0) continue;
          final dy = b.y - a.y;
          final distance2 = dx * dx + dy * dy;
          if (distance2 >= projected2) continue;
          final distance = math.sqrt(distance2);
          final nx = distance == 0 ? 1.0 : dx / distance;
          final ny = distance == 0 ? 0.0 : dy / distance;
          final delta = (math.sqrt(projected2) - distance) / 2;
          a.x -= nx * delta;
          a.y -= ny * delta;
          b.x += nx * delta;
          b.y += ny * delta;
          final approach = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny;
          if (approach >= 0) continue;
          final impulse = -.965 * approach;
          a.vx -= nx * impulse;
          a.vy -= ny * impulse;
          b.vx += nx * impulse;
          b.vy += ny * impulse;
        }
      }
      for (final ball in balls) {
        final limit = wall - radius * math.max(1.0, ball.scale);
        final d2 = ball.x * ball.x + ball.y * ball.y;
        if (d2 <= limit * limit) continue;
        final d = math.sqrt(d2);
        final nx = ball.x / d, ny = ball.y / d;
        ball.x = nx * limit;
        ball.y = ny * limit;
        final speed = ball.vx * nx + ball.vy * ny;
        if (speed <= 0) continue;
        ball.vx -= 1.86 * speed * nx;
        ball.vy -= 1.86 * speed * ny;
      }
    }
  }
}
