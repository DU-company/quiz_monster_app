import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/mini_game/throw/widgets/throw_geometry.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

ThrowPose _pose(
  ThrowGame game,
  int index,
  int count,
  int face, {
  double t = 1,
}) => ThrowPose.at(
  game: game,
  index: index,
  count: count,
  from: game == ThrowGame.dice ? 7 - face : 1 - face,
  to: face,
  rollId: 3,
  progress: t,
);

Rect _bounds(ThrowPose pose, Iterable<Vector3> points) => points
    .map(pose.project)
    .map((p) => Rect.fromPoints(p, p))
    .reduce((a, b) => a.expandToInclude(b));

void main() {
  test('모든 주사위 위치에서 목표 면이 가장 위에 있고 반대쪽은 보이지 않는다', () {
    for (var count = 1; count <= 6; count++) {
      final occupied = <Rect>[];
      for (var i = 0; i < count; i++) {
        for (var face = 1; face <= 6; face++) {
          final pose = _pose(ThrowGame.dice, i, count, face);
          final normal = dieNormals[face - 1];
          final back = dieNormals[6 - face];
          expect(normal.dot(back), -1);
          expect(pose.visible(normal, normal), isTrue);
          expect(pose.visible(back, back), isFalse);
          expect(
            pose.rotation.transformed(normal).z,
            greaterThan(.85),
          );
          final bounds = _bounds(pose, [
            for (final x in [-1.0, 1.0])
              for (final y in [-1.0, 1.0])
                for (final z in [-1.0, 1.0]) Vector3(x, y, z),
          ]);
          expect(
            occupied.any(bounds.overlaps),
            isFalse,
            reason: '$count개 중 $i, $face',
          );
          if (face == 6) occupied.add(bounds);
        }
      }
    }
  });

  test('윷 16조합에서 정착한 평면과 표식 위치가 판정 입력과 같고 서로 가리지 않는다', () {
    for (var mask = 0; mask < 16; mask++) {
      final occupied = <Rect>[];
      for (var i = 0; i < 4; i++) {
        final face = mask >> i & 1;
        final pose = _pose(ThrowGame.yut, i, 4, face);
        expect(
          pose.visible(Vector3(0, 0, 1), Vector3(0, 0, .44)),
          face == 1,
        );
        final bounds = _bounds(pose, [
          for (final x in [-1.0, 1.0])
            for (final y in [-5.8, 5.8])
              for (final z in [-.56, .44]) Vector3(x, y, z),
        ]);
        expect(
          occupied.any(bounds.overlaps),
          isFalse,
          reason: '$mask, $i',
        );
        occupied.add(bounds);
      }
    }
  });

  test('이전 결과에서 시작해 감쇠하는 튕김 뒤 바닥에 멈춘다', () {
    for (final game in ThrowGame.values) {
      ThrowPose at(double t) => _pose(game, 0, 4, 1, t: t);
      final previous = _pose(
        game,
        0,
        4,
        game == ThrowGame.dice ? 6 : 0,
      );
      final tip = Vector3(.5, 1, .5);
      expect(
        (at(0).project(tip) - previous.project(tip)).distance,
        lessThan(.0001),
      );
      expect(at(0).lift, 0);
      expect(at(.32).lift, greaterThan(at(.75).lift));
      expect(at(.75).lift, greaterThan(at(.91).lift));
      expect(at(.91).lift, greaterThan(0));
      expect(at(1).lift, closeTo(0, .001));
    }
  });
}
