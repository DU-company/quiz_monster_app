import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/ball_machine.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/ball_physics.dart';

void main() {
  test('한 명부터 기존 상한을 넘는 명단까지 공이 겹치지 않고 통 안에 배치된다', () {
    for (final n in [for (var i = 1; i <= 17; i++) i, 33, 64, 100]) {
      final field = BallField(
        List.generate(n, (i) => i),
        capacity: n,
      );
      var clearance = double.infinity;
      for (final (i, a) in field.balls.indexed) {
        clearance = math.min(
          clearance,
          BallField.wall - field.radius - a.center.distance,
        );
        for (var j = 0; j < i; j++) {
          final distance =
              (a.center - field.balls[j].center).distance;
          clearance = math.min(
            clearance,
            distance - 2 * field.radius,
          );
        }
      }
      expect(clearance, greaterThanOrEqualTo(0), reason: '공 $n개');
    }
  });

  test('한 명과 대규모 명단 모두 선택한 공만 배출하고 나머지 ID 순서를 유지한다', () {
    for (final count in [1, 17, 33, 100]) {
      final ids = List.generate(count, (i) => i);
      final winner = count ~/ 2;
      final field = BallField(ids, capacity: count)
        ..begin(winner, 1)
        ..advance(1);
      expect(field.output, winner);
      expect(
        field.balls.map((b) => b.id),
        ids.where((id) => id != winner),
      );
      for (final ball in field.balls) {
        expect(
          ball.center.distance + field.radius,
          lessThanOrEqualTo(BallField.wall + .0001),
        );
      }
    }
  });

  test('두 공은 충돌하면 반대로 튕기고 벽 밖으로 나가지 않는다', () {
    final field = BallField([6, 13], capacity: 16)..begin(6, 1);
    final a = field.balls.first, b = field.balls.last;
    a
      ..x = -field.radius
      ..y = 0
      ..vx = 100
      ..vy = 0;
    b
      ..x = field.radius
      ..y = 0
      ..vx = -100
      ..vy = 0;
    field.advance(1 / BallField.ticks);
    expect(a.vx, lessThan(0));
    expect(b.vx, greaterThan(0));
    expect(
      (b.center - a.center).distance,
      greaterThanOrEqualTo(2 * field.radius),
    );
    b
      ..x = BallField.wall - field.radius
      ..vx = 100;
    field.advance(2 / BallField.ticks);
    expect(b.vx, lessThan(0));
    expect(
      b.center.distance,
      closeTo(BallField.wall - field.radius, .0001),
    );
  });

  test('참여자 16명을 섞을 때 프레임 지연에 관계없이 선택 ID 하나만 출구를 통과한다', () {
    final ids = List.generate(16, (i) => i);
    final field = BallField(ids, capacity: 16)..begin(9, 5);
    final selected = field.balls[9];
    final ready = selected.center;
    double farthest = 0;
    for (var i = 1; i < BallField.gate; i++) {
      field.advance(i / BallField.ticks);
      for (final ball in field.balls) {
        farthest = math.max(
          farthest,
          ball.center.distance + field.radius,
        );
      }
      expect(field.output, isNull);
      if (i == 200) expect(selected.center, isNot(ready));
    }
    expect(farthest, lessThanOrEqualTo(BallField.wall + .0001));
    expect(selected.x, closeTo(0, 1));
    expect(selected.y, closeTo(BallField.wall - field.radius, 1));
    field.advance(BallField.gate / BallField.ticks);
    expect(field.exitProgress, 0);
    expect(field.output, 9);
    field.advance(.96);
    expect(field.output, 9);
    expect(field.exitProgress, inExclusiveRange(0, 1));
    field.advance(1);
    expect(field.exitProgress, 1);
    expect(field.balls.map((b) => b.id), ids.where((id) => id != 9));
    final skipped = BallField(ids, capacity: 16)
      ..begin(9, 5)
      ..advance(.27)
      ..advance(1);
    expect(skipped.output, 9);
    expect(
      skipped.balls.map((b) => b.center),
      field.balls.map((b) => b.center),
    );
  });

  test('섞을 때 깊이가 다른 공이 교차하고, 정착하면 이름이 가려지지 않는다', () {
    var crossed = false;
    for (var n = 2; n <= 16; n++) {
      final field = BallField(List.generate(n, (i) => i), capacity: n)
        ..begin(n - 1, 3);
      for (var frame = 1; frame <= BallField.ticks; frame++) {
        field.advance(frame / BallField.ticks);
        for (final (i, a) in field.balls.indexed) {
          expect(
            a.center.distance + a.scale * field.radius,
            lessThanOrEqualTo(BallField.wall + .0001),
          );
          for (var j = 0; j < i; j++) {
            final b = field.balls[j];
            final distance = (a.center - b.center).distance;
            if (frame < BallField.mixEnd &&
                distance < field.radius &&
                (a.depth - b.depth).abs() > 1) {
              crossed = true;
            }
            if (frame == BallField.ticks) {
              expect(a.depth, 0);
              expect(
                distance,
                greaterThanOrEqualTo(2 * field.radius),
              );
            }
          }
        }
      }
      expect(field.output, n - 1);
    }
    expect(crossed, isTrue);
  });

  test('16명이 모두 뽑힐 때까지 당첨자가 한 명씩 빠지고 마지막 한 명만 트레이에 남는다', () {
    final ids = List.generate(16, (i) => i);
    final field = BallField(ids, capacity: ids.length);
    for (final (index, id) in ids.indexed) {
      field
        ..begin(id, index + 1)
        ..advance(1)
        ..settle(id);
      expect(field.output, id);
      expect(field.balls.map((ball) => ball.id), ids.skip(index + 1));
    }
    expect(field.balls, isEmpty);
  });

  testWidgets('동명이인 두 명을 각각 뽑고 재시작하면 트레이가 비고 모든 공이 돌아온다', (
    tester,
  ) async {
    final controller = AnimationController(vsync: tester);
    addTearDown(controller.dispose);
    final key = GlobalKey();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    Future<void> mount(
      int id, {
      bool running = false,
      bool reduced = false,
    }) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 350,
                height: 340,
                child: BallMachine(
                  labels: const {0: '동명이인 1', 1: '동명이인 2'},
                  candidates: switch (id) {
                    0 => const [0, 1],
                    1 => running ? const [0, 1] : const [0],
                    _ => running ? const [0] : const [],
                  },
                  winnerId: id == 0 ? null : 2 - id,
                  animation: controller,
                  running: running,
                  reduced: reduced,
                  runId: id,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Future<({int tray, int globeInk})> snapshot() async {
      final boundary =
          key.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final rgba = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final data = await image.toByteData();
          var ink = 0;
          // 통 아래쪽의 검은 받침대가 시작하는 y=245는 제외한다.
          for (var y = 9; y < 245; y++) {
            for (var x = 56; x < 295; x++) {
              if ((x - 175) * (x - 175) + (y - 128) * (y - 128) >=
                  119 * 119) {
                continue;
              }
              // 통과 반사광보다 어두운 공의 외곽선과 글자를 센다.
              if (data!.getUint8((350 * y + x) * 4) < 100) ink++;
            }
          }
          return (
            tray: data!.getUint32((350 * 269 + 175) * 4),
            globeInk: ink,
          );
        } finally {
          image.dispose();
        }
      });
      return rgba!;
    }

    final red = container
        .read(themeServiceProvider)
        .color
        .primary
        .toARGB32();
    final winnerColor = ((red << 8) | 0xff) & 0xffffffff;
    await mount(0);
    final initial = await snapshot();
    final empty = initial.tray;
    expect(initial.globeInk, greaterThan(0));
    expect(empty, isNot(winnerColor));
    await mount(1, running: true);
    controller.value = .7;
    await tester.pump();
    expect((await snapshot()).tray, empty);
    controller.value = 1;
    await tester.pump();
    expect((await snapshot()).tray, isNot(winnerColor));
    await mount(1);
    final first = await snapshot();
    expect(first.tray, winnerColor);
    expect(first.globeInk, inExclusiveRange(0, initial.globeInk));
    controller.value = 0;
    await mount(2, running: true, reduced: true);
    controller.value = .98;
    await tester.pump();
    expect((await snapshot()).tray, empty);
    await mount(2, reduced: true);
    expect(await snapshot(), (tray: winnerColor, globeInk: 0));
    await mount(0);
    expect(await snapshot(), initial);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
