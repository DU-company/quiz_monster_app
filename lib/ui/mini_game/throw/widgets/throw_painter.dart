import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/mini_game/throw/widgets/throw_geometry.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

class ThrowPainter extends CustomPainter {
  ThrowPainter(
    this.game,
    this.state,
    this.animation, {
    required this.reduced,
  }) : super(repaint: animation);

  final ThrowGame game;
  final ThrowState state;
  final Animation<double> animation;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final count = state.faces.length;
    final dice = game == ThrowGame.dice;
    final progress = state.phase != ThrowPhase.rolling
        ? 1.0
        : reduced
        ? 0.0
        : animation.value;
    final zoom = math.min(size.width, size.height) / 390;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(zoom);
    canvas.translate(-195, -195);
    final poses = List.generate(
      count,
      (i) => ThrowPose.at(
        game: game,
        index: i,
        count: count,
        from: state.previousFaces[i],
        to: state.faces[i],
        rollId: state.rollId,
        progress: progress,
      ),
    );
    for (final pose in poses) {
      _shadow(canvas, pose, dice);
    }
    for (var i = 0; i < count; i++) {
      if (dice) {
        _die(canvas, poses[i], i.isEven);
      } else {
        _stick(canvas, poses[i], i == YutResult.markedIndex);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ThrowPainter old) =>
      old.state != state ||
      old.game != game ||
      old.reduced != reduced ||
      old.animation != animation;
}

void _shadow(Canvas canvas, ThrowPose pose, bool dice) {
  final alpha = 1 - pose.lift / 90;
  canvas.save();
  canvas.translate(
    pose.ground.dx + pose.scale * .21,
    pose.ground.dy + pose.scale * (dice ? 1.03 : .55),
  );
  if (!dice) {
    canvas.rotate(
      math.atan2(
        -pose.rotation.entry(0, 1),
        pose.rotation.entry(1, 1),
      ),
    );
  }
  canvas.scale(
    pose.scale * (dice ? 1.85 : 1.6),
    pose.scale * (dice ? .76 : 6.8),
  );
  final shader = ui.Gradient.radial(
    Offset.zero,
    1,
    [
      Color.fromRGBO(49, 35, 21, .34 * alpha),
      Color.fromRGBO(49, 35, 21, .14 * alpha),
      const Color(0x00312315),
    ],
    const [0, .58, 1],
  );
  canvas.drawCircle(Offset.zero, 1, Paint()..shader = shader);
  canvas.restore();
}

final _light = Vector3(-.55, -.62, .95)..normalize();
final _highlight = Vector3(-.3, -.37, 1)..normalize();

// 면별 로컬 좌표를 공유해 눈과 둥근 모서리가 같은 축으로 회전한다.
class _Face {
  _Face(this.normal) {
    u = normal.x == 0 ? Vector3(1, 0, 0) : Vector3(0, 0, 1);
    v = normal.cross(u);
  }
  final Vector3 normal;
  late final Vector3 u, v;

  Vector3 point(double x, double y) => normal + u * x + v * y;
}

final _faces = dieNormals.map(_Face.new).toList();
final _cube = _RoundedCube();

class _RoundedCube {
  final points = <Vector3>[];
  final normals = <Vector3>[];
  final triangles = <int>[];

  _RoundedCube() {
    // 내부 정육면체의 가장 가까운 점에서 반지름만큼 확장한 표면.
    const edge = .81;
    const grid = [-1.0, -.92, -.86, -edge, edge, .86, .92, 1.0];
    final n = grid.length;
    for (final face in _faces) {
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          final p = face.point(grid[x], grid[y]);
          final center = p.clone()..clampScalar(-edge, edge);
          final normal = (p - center)..normalize();
          final i = points.length;
          points.add(center + normal * (1 - edge));
          normals.add(normal);
          if (x > 0 && y > 0) {
            triangles.addAll([
              i - n - 1,
              i - n,
              i,
              i - n - 1,
              i,
              i - 1,
            ]);
          }
        }
      }
    }
  }

  void draw(Canvas canvas, ThrowPose pose, bool dark) {
    final xy = Float32List(points.length * 2);
    final colors = Int32List(points.length);
    for (var i = 0; i < points.length; i++) {
      final p = pose.project(points[i]);
      xy[2 * i] = p.dx;
      xy[2 * i + 1] = p.dy;
      final normal = pose.rotation.transformed(normals[i]);
      final diffuse = normal.dot(_light);
      final shine = math.pow(
        math.max(0.0, normal.dot(_highlight)),
        24,
      );
      final tone =
          (dark
                  ? 25 + 17 * diffuse + 39 * shine
                  : 183 + 67 * diffuse + 12 * shine)
              .round()
              .clamp(0, 249);
      colors[i] =
          0xff000000 |
          ((tone + (dark ? 0 : 5)) << 16) |
          (tone << 8) |
          (tone + (dark ? 2 : -7));
    }
    // 원근 투영 후 반대 방향을 향하는 삼각형은 그리지 않는다.
    final indices = Uint16List(triangles.length);
    var length = 0;
    for (var i = 0; i < triangles.length; i += 3) {
      final a = triangles[i] * 2,
          b = triangles[i + 1] * 2,
          c = triangles[i + 2] * 2;
      if ((xy[b] - xy[a]) * (xy[c + 1] - xy[a + 1]) <=
          (xy[b + 1] - xy[a + 1]) * (xy[c] - xy[a])) {
        continue;
      }
      indices[length++] = triangles[i];
      indices[length++] = triangles[i + 1];
      indices[length++] = triangles[i + 2];
    }
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      xy,
      colors: colors,
      indices: Uint16List.sublistView(indices, 0, length),
    );
    canvas.drawVertices(mesh, BlendMode.src, Paint());
    mesh.dispose();
  }
}

const _pipLayout = [
  [4],
  [0, 8],
  [0, 4, 8],
  [0, 2, 6, 8],
  [0, 2, 4, 6, 8],
  [0, 2, 3, 5, 6, 8],
];

final _circle = List.generate(
  24,
  (i) => Offset.fromDirection(math.pi * i / 12),
);

void _die(Canvas canvas, ThrowPose pose, bool dark) {
  _cube.draw(canvas, pose, dark);
  for (var i = 0; i < _faces.length; i++) {
    final face = _faces[i];
    if (!pose.visible(face.normal, face.normal)) continue;
    final light = pose.rotation.transformed(face.normal).dot(_light);
    final value = (212 + 39 * light).round();
    final paint = Paint()
      ..color = i == 0
          ? const Color(0xffd6391e)
          : dark
          ? Color.fromARGB(255, value, value, value - 4)
          : const Color(0xff232323);
    final radius = i == 0 ? .21 : .15;
    for (final pip in _pipLayout[i]) {
      final x = (pip % 3 - 1) * .50, y = (pip ~/ 3 - 1) * .50;
      final path = Path()
        ..addPolygon([
          for (final dir in _circle)
            pose.project(
              face.point(x + radius * dir.dx, y + radius * dir.dy),
            ),
        ], true);
      canvas.drawPath(path, paint);
    }
  }
}

void _stick(Canvas canvas, ThrowPose pose, bool marked) {
  const end = 5.8;
  const z = .44;
  const steps = 40;
  Offset flat(double x, double y) => pose.project(Vector3(x, y, z));
  Offset arc(double a, double y, [double r = 1]) =>
      pose.project(Vector3(r * math.cos(a), y, z - r * math.sin(a)));
  final paint = Paint();
  // 원주를 따라 나뭇결과 광량이 변한다. 축 방향의 두 끝면도 별개로 투영한다.
  for (var i = 0; i < steps; i++) {
    final a = i * math.pi / steps, b = (i + 1) * math.pi / steps;
    final mid = (a + b) / 2;
    final n = Vector3(math.cos(mid), 0, -math.sin(mid));
    if (!pose.visible(n, n + Vector3(0, 0, z))) continue;
    final diffuse = pose.rotation.transformed(n).dot(_light);
    final k = .69 + .43 * diffuse + .035 * math.sin(i * 13.8);
    paint.color = Color.fromARGB(
      255,
      (184 * k).round(),
      (132 * k).round(),
      (82 * k).round(),
    );
    final strip = Path()
      ..addPolygon([
        arc(a, -end),
        arc(b, -end),
        arc(b, end),
        arc(a, end),
      ], true);
    canvas.drawPath(strip, paint);
    // 인접한 곡면 조각 사이의 서브픽셀 틈을 메운다.
    canvas.drawLine(
      arc(a, -end),
      arc(a, end),
      paint..strokeWidth = .85,
    );
  }
  if (pose.visible(Vector3(0, 0, 1), Vector3(0, 0, z))) {
    final face = Path()
      ..addPolygon([
        flat(-1, -end),
        flat(1, -end),
        flat(1, end),
        flat(-1, end),
      ], true);
    paint.shader = ui.Gradient.linear(
      flat(-1, 0),
      flat(1, 0),
      const [Color(0xffc89763), Color(0xfff2d4a5), Color(0xffdbac74)],
      const [0, .4, 1],
    );
    canvas.drawPath(face, paint);
    paint
      ..shader = null
      ..color = const Color(0x306d401d)
      ..strokeWidth = .045 * pose.scale;
    for (var i = 1; i < 12; i++) {
      final x = i / 6 - 1;
      canvas.drawLine(
        flat(x, -end),
        flat(x + .046 * math.sin(i * 4), end),
        paint,
      );
    }
    for (final y in [-3.55, 0.0, 3.55]) {
      paint.color = marked && y == 0
          ? const Color(0xffc03216)
          : const Color(0xff613b23);
      for (final d in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()..addPolygon([
            flat(-.62 * d, y - .65),
            flat(-.43 * d, y - .79),
            flat(.62 * d, y + .65),
            flat(.43 * d, y + .79),
          ], true),
          paint,
        );
      }
    }
  }
  for (final sign in [-1.0, 1.0]) {
    final y = end * sign;
    if (!pose.visible(Vector3(0, sign, 0), Vector3(0, y, z))) {
      continue;
    }
    for (final radius in [1.0, .77, .50, .25]) {
      final cap = Path()
        ..addPolygon([
          for (var i = 0; i <= steps; i++)
            arc(i * math.pi / steps, y, radius),
        ], true);
      paint
        ..style = radius == 1
            ? PaintingStyle.fill
            : PaintingStyle.stroke
        ..strokeWidth = pose.scale * .04
        ..color = radius == 1
            ? const Color(0xff976337)
            : const Color(0xff754926);
      canvas.drawPath(cap, paint);
    }
    paint.style = PaintingStyle.fill;
  }
}
