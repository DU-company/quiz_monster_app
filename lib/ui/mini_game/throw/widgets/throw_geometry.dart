import 'dart:math' as math;
import 'dart:ui';

import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:vector_math/vector_math_64.dart'
    show Matrix3, Vector3;

// 로컬 +Z가 1, +Y가 2, +X가 3인 오른손 좌표계. 카메라는 +Z 쪽에 있다.
final dieNormals = [
  Vector3(0, 0, 1),
  Vector3(0, 1, 0),
  Vector3(1, 0, 0),
  Vector3(-1, 0, 0),
  Vector3(0, -1, 0),
  Vector3(0, 0, -1),
];

(double, double) _angles(ThrowGame game, int face) {
  if (game == ThrowGame.yut) return (0, face == 1 ? 0 : math.pi);
  return switch (face) {
    1 => (0, 0),
    2 => (math.pi / 2, 0),
    3 => (0, -math.pi / 2),
    4 => (0, math.pi / 2),
    5 => (-math.pi / 2, 0),
    6 => (0, math.pi),
    _ => throw ArgumentError.value(face),
  };
}

double _bounce(double t) {
  double arc(double x) => 4 * x * (1 - x);
  if (t < .66) return arc(t / .66);
  if (t < .89) return .16 * arc((t - .66) / .23);
  return .025 * arc((t - .89) / .11);
}

class ThrowPose {
  ThrowPose._(
    this.rotation,
    this.ground,
    this.scale,
    this.lift,
    this.focal,
  );
  final Matrix3 rotation;
  final Offset ground;
  final double scale;
  final double lift;
  final double focal;

  // 390 × 390 기준으로 위치와 크기를 정하고 마지막에 화면 크기를 반영한다.
  factory ThrowPose.at({
    required ThrowGame game,
    required int index,
    required int count,
    required int from,
    required int to,
    required int rollId,
    required double progress,
  }) {
    final dice = game == ThrowGame.dice;
    final sign = index.isEven ? -1.0 : 1.0;
    final cols = count > 4 ? 3 : math.min(2, count);
    final rows = (count / cols).ceil();
    final row = index ~/ cols;
    final rowCount = math.min(cols, count - row * cols);
    final size = dice
        ? const [0.0, 77.0, 52.0, 43.0, 43.0, 34.0, 34.0][count]
        : 19.0;
    final x = dice
        ? (index % cols - (rowCount - 1) / 2) * size * 3.25
        : (index - 1.5) * 70;
    final y = dice
        ? (row - (rows - 1) / 2) * size * 3.26 +
              (count == 2 ? 27 * sign : 0)
        : const [16.0, -16.0, 5.0, -4.0][index];

    final seed = index * 2.4 + rollId * 1.7;
    final t = (progress * (1.04 + .04 * math.cos(seed))).clamp(
      0.0,
      1.0,
    );
    final air = _bounce(t);
    final sway = math.sin(math.pi * t);
    final spin = 1 - math.pow(1 - t, 1.85).toDouble();
    final (x0, y0) = _angles(game, from);
    final (x1, y1) = _angles(game, to);
    final pitch =
        x0 +
        (x1 - x0) * spin +
        (dice
            ? math.pi * 2 * spin
            : .7 * sway * math.cos(seed + 5 * t));
    final turns = dice ? 1 : 2 + (index + rollId) % 2;
    final yaw = y0 + (y1 - y0 + sign * turns * 2 * math.pi) * spin;
    final roll = dice
        ? sign * (count == 2 ? .31 : .19)
        : const [-.14, .04, -.06, .13][index];
    final rotation =
        Matrix3.rotationZ(
            roll + sway * math.sin(seed) * (dice ? .65 : .21),
          )
          ..multiply(Matrix3.rotationY(dice ? sign * .29 : .15))
          ..multiply(Matrix3.rotationX(dice ? .43 : .28))
          ..multiply(Matrix3.rotationY(yaw))
          ..multiply(Matrix3.rotationX(pitch));
    return ThrowPose._(
      rotation,
      Offset(195 + x + sway * 10 * math.cos(seed), 205 + y),
      size,
      air * (dice && rows == 1 ? 63 : 44),
      dice ? 15 : 36,
    );
  }

  Offset project(Vector3 point) =>
      projectRotated(rotation.transformed(point));

  Offset projectRotated(Vector3 point) {
    final factor = scale * focal / (focal - point.z);
    return ground + Offset(point.x * factor, point.y * factor - lift);
  }

  bool visible(Vector3 normal, Vector3 point) =>
      rotation.transformed(normal).z * focal > normal.dot(point);
}
