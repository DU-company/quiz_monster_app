import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_field.dart';

class _Bound extends Fake implements Random {
  _Bound(this.max);
  final bool max;
  int calls = 0;
  @override
  int nextInt(int upper) {
    calls++;
    return max ? upper - 1 : 0;
  }
}

class _Centered extends Fake implements Random {
  @override
  int nextInt(int upper) => 0;
  @override
  double nextDouble() => .5;
}

List<Offset> _positions(FlyField field) =>
    field.flies.map((fly) => fly.center).toList();

double _clearance(FlyField field, Size size) {
  var result = double.infinity;
  final radius = field.diameter / 2;
  for (final fly in field.flies) {
    final p = fly.center;
    result = min(result, min(p.dx, size.width - p.dx) - radius);
    result = min(result, min(p.dy, size.height - p.dy) - radius);
  }
  return result;
}

void main() {
  const size = Size(350, 492);
  const frame = Duration(microseconds: 16667);
  FlyField field({Size area = size, int seed = 17}) =>
      FlyField(count: 18, size: area, random: Random(seed));

  test('새 문제에서만 한 번 추첨하고 각 난이도의 양 끝값을 포함한다', () {
    for (final (level, low, high) in [
      (null, 6, 18),
      (1, 6, 12),
      (2, 8, 14),
      (3, 12, 18),
    ]) {
      for (final max in [true, false]) {
        final random = _Bound(max);
        final count = rollFlyCount(level, random);
        expect(count, max ? high : low);
        expect(random.calls, 1);
      }
    }
  });

  test('18마리가 좁은 화면에서도 경계 안에서 독립적으로 움직인다', () {
    for (final area in [
      size,
      const Size(280, 208),
      const Size(186, 88),
    ]) {
      final board = field(area: area);
      final initial = _positions(board);
      final angles = board.flies.map((fly) => fly.heading).toList();
      var clearance = _clearance(board, area);
      var biggestStep = 0.0;
      for (var i = 0; i < 600; i++) {
        final previous = _positions(board);
        board.advance(frame);
        clearance = min(clearance, _clearance(board, area));
        for (final fly in board.flies) {
          biggestStep = max(
            biggestStep,
            (fly.center - previous[fly.id]).distance,
          );
        }
      }
      expect(board.flies, hasLength(18));
      expect(clearance, greaterThanOrEqualTo(-1e-8), reason: '$area');
      expect(biggestStep, lessThanOrEqualTo(board.diameter * .04));
      for (final fly in board.flies) {
        expect(fly.center, isNot(initial[fly.id]));
        expect(fly.heading, isNot(angles[fly.id]));
        expect(fly.number, isNull);
      }
    }
  });

  test('서로 지나갈 때 궤적을 막지 않고 겹친 상태에서도 정답 번호만 분리한다', () {
    for (final area in [size, const Size(186, 88)]) {
      final board = field(area: area);
      bool overlap() => board.flies.any(
        (fly) => board.flies
            .take(fly.id)
            .any(
              (other) =>
                  (fly.center - other.center).distance <
                  board.diameter * .18,
            ),
      );
      expect(overlap(), isFalse);
      for (var i = 0; i < 600 && !overlap(); i++) {
        board.advance(frame);
      }
      expect(overlap(), isTrue);
      final stopped = _positions(board);
      final diameter = board.diameter;
      board.reveal();
      expect(_positions(board), stopped);
      for (final target in [area, area * 1.25, area]) {
        board.resize(target);
        final rects = <Rect>[];
        for (final fly in board.flies) {
          final rect = Rect.fromCenter(
            center: fly.labelCenter!,
            width: board.labelSize,
            height: board.labelSize,
          );
          expect(rect.left, greaterThanOrEqualTo(-1e-8));
          expect(rect.top, greaterThanOrEqualTo(-1e-8));
          expect(rect.right, lessThanOrEqualTo(target.width + 1e-8));
          expect(
            rect.bottom,
            lessThanOrEqualTo(target.height + 1e-8),
          );
          expect(rects.any(rect.overlaps), isFalse);
          rects.add(rect);
        }
      }
      expect(board.diameter, closeTo(diameter, 1e-8));
    }
  });

  test('같은 경과 시간은 같은 위치로 이어지고 긴 프레임에서 순간 이동하지 않는다', () {
    final a = field(), b = field();
    for (var n = 0; n < 50; n++) {
      a.advance(const Duration(milliseconds: 20));
      b.advance(const Duration(milliseconds: 10));
      b.advance(const Duration(milliseconds: 10));
    }
    expect(_positions(a), _positions(b));
    a.advance(const Duration(seconds: 3));
    b.advance(const Duration(milliseconds: 50));
    expect(_positions(a), _positions(b));
    expect(_clearance(a, size), greaterThanOrEqualTo(-1e-8));
    a.advance(Duration.zero);
    a.advance(const Duration(milliseconds: -7));
    expect(_positions(a), _positions(b));
  });

  test('크기 변경은 수량·ID·상대 좌표를 유지하며 번호 영역까지 다시 맞춘다', () {
    final board = field()..advance(frame);
    final start = _positions(board);
    final ids = board.flies.map((fly) => fly.id).toList();
    final diameter = board.diameter;
    for (final area in [
      Size.zero,
      const Size(180, 460),
      const Size(580, 120),
      size,
    ]) {
      board.resize(area);
      if (area.isEmpty) continue;
      expect(board.flies.map((fly) => fly.id), ids);
      expect(_clearance(board, area), greaterThanOrEqualTo(-1e-8));
      for (final fly in board.flies) {
        final projected = start[fly.id].scale(
          area.width / size.width,
          area.height / size.height,
        );
        expect((fly.center - projected).distance, lessThan(1e-8));
      }
    }
    expect(board.diameter, closeTo(diameter, 1e-8));
    board.advance(frame);
    expect(_clearance(board, size), greaterThanOrEqualTo(-1e-8));
  });

  test('만료와 정답 입력 순서에 관계없이 정지 좌표와 번호가 유지된다', () {
    for (final expired in [false, true]) {
      final board = field()..advance(frame);
      final last = _positions(board);
      if (expired) {
        board.stop();
        board.advance(frame);
        expect(board.revealed, isFalse);
        expect(
          board.flies.every((fly) => fly.number == null),
          isTrue,
        );
      }
      board.reveal();
      expect(board.stopped, isTrue);
      expect(board.revealed, isTrue);
      final numbered = board.flies.toList()
        ..sort((a, b) => a.number!.compareTo(b.number!));
      expect(
        numbered.map((fly) => fly.number),
        List.generate(18, (i) => i + 1),
      );
      for (var i = 1; i < numbered.length; i++) {
        expect(
          numbered[i].center.dy,
          greaterThanOrEqualTo(numbered[i - 1].center.dy),
        );
      }
      board.stop();
      board.advance(const Duration(seconds: 10));
      board.reveal();
      expect(_positions(board), last);
      final numbers = board.flies.map((fly) => fly.number).toList();
      board.resize(const Size(250, 190));
      expect(board.flies.map((fly) => fly.number), numbers);
      expect(
        _clearance(board, const Size(250, 190)),
        greaterThanOrEqualTo(-1e-8),
      );
    }
  });

  test('같은 높이에서는 왼쪽부터 번호를 매긴다', () {
    final board = FlyField(
      count: 6,
      size: const Size(600, 100),
      random: _Centered(),
    )..reveal();
    final row = board.flies.toList()
      ..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    expect(row.map((fly) => fly.center.dy).toSet(), {50.0});
    expect(row.map((fly) => fly.number), [1, 2, 3, 4, 5, 6]);
  });
}
