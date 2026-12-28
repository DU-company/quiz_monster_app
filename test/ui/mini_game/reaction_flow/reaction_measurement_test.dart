import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_measurement.dart';

class _Delay extends Fake implements Random {
  _Delay(this.extra);
  final int extra;

  @override
  int nextInt(int max) {
    expect(max, 2000);
    return extra;
  }
}

Duration _ms(int value) => Duration(milliseconds: value);

ReactionMeasurement _game({
  int extra = 0,
  ReactionTiming timing = ReactionTiming.callbackEstimate,
  void Function()? onChanged,
}) {
  final game = ReactionMeasurement(
    onChanged: onChanged ?? () {},
    random: _Delay(extra),
    timing: timing,
  );
  addTearDown(game.dispose);
  return game;
}

void main() {
  for (final extra in [0, 1999]) {
    testWidgets('모든 손이 떨어진 뒤 ${2000 + extra}ms에 표시만 요청한다', (
      tester,
    ) async {
      final game = _game(extra: extra)
        ..pointerDown(1)
        ..pointerDown(2)
        ..next()
        ..release(1);
      await tester.pump(_ms(5000));
      expect(game.phase, ReactionPhase.waitingForRelease);
      game.release(2);
      await tester.pump(_ms(1999 + extra));
      expect(game.phase, ReactionPhase.waiting);
      await tester.pump(_ms(1));
      expect(game.phase, ReactionPhase.signalRequested);
      game.pointerDown(3);
      expect(game.phase, ReactionPhase.falseStart);
      expect(game.records, isEmpty);
    });
  }

  testWidgets('근사 측정은 첫 신호 프레임 이후 최초 접촉까지 같은 시계로 잰다', (tester) async {
    final game = _game()..next();
    await tester.pump(_ms(2000));
    await tester.pump(_ms(120));
    game.signalPresented(game.attempt, alignedTime: _ms(999999));
    await tester.pump(_ms(18));
    game.signalPresented(game.attempt);
    await tester.pump(_ms(200));
    game.pointerDown(1, alignedTime: _ms(100));
    expect(game.records, [_ms(218)]);
    game.pointerDown(1);
    game.pointerDown(2);
    await tester.pump(_ms(750));
    game.release(1);
    expect(game.records, [_ms(218)]);
    game.next();
    await tester.pump(_ms(5000));
    expect(game.phase, ReactionPhase.waitingForRelease);
    game.release(2);
    expect(game.phase, ReactionPhase.waiting);
    game.dispose();
  });

  testWidgets('공통 시간축을 쓰면 콜백 도착 지연과 무관하게 50·51·218ms를 그대로 기록한다', (
    tester,
  ) async {
    final game = _game(timing: ReactionTiming.aligned);
    for (final ms in [50, 51, 218]) {
      game.next();
      await tester.pump(_ms(2000));
      final start = _ms(10000 * game.attempt);
      game.signalPresented(game.attempt, alignedTime: start);
      await tester.pump(_ms(500));
      game.pointerDown(1, alignedTime: start + _ms(ms));
      expect(game.records.last, _ms(ms));
      game.release(1);
    }
    expect(game.records, [_ms(50), _ms(51), _ms(218)]);
  });

  testWidgets('부정 출발은 현재 회차만 다시 시작하고 이전 대기 타이머를 폐기한다', (
    tester,
  ) async {
    final game = _game()..next();
    await tester.pump(_ms(2000));
    game.signalPresented(game.attempt);
    await tester.pump(_ms(85));
    game
      ..pointerDown(1)
      ..release(1)
      ..next();
    await tester.pump(_ms(1000));
    game
      ..pointerDown(2)
      ..release(2);
    expect(game.phase, ReactionPhase.falseStart);
    expect(game.step, 2);
    game.next();
    await tester.pump(_ms(1000));
    expect(game.phase, ReactionPhase.waiting);
    await tester.pump(_ms(1000));
    expect(game.phase, ReactionPhase.signalRequested);
    expect(game.records, [_ms(85)]);
    expect(game.step, 2);
  });

  testWidgets('공통 시각 누락이나 음수 간격은 근사 시각과 섞거나 0으로 보정하지 않는다', (
    tester,
  ) async {
    final game = _game(timing: ReactionTiming.aligned);
    for (final (frame, input) in [
      (null, _ms(200)),
      (_ms(100), null),
      (_ms(100), _ms(99)),
      (_ms(-1), _ms(10)),
    ]) {
      game.next();
      await tester.pump(_ms(2000));
      game.signalPresented(game.attempt, alignedTime: frame);
      game
        ..pointerDown(1, alignedTime: input)
        ..release(1);
      expect(game.phase, ReactionPhase.invalidTime);
      expect(game.records, isEmpty);
      expect(game.step, 1);
    }
    game.next();
    await tester.pump(_ms(2000));
    game.signalPresented(game.attempt, alignedTime: _ms(100));
    game.pointerDown(1, alignedTime: _ms(100));
    expect(game.records.single, Duration.zero);
  });

  testWidgets('대기·신호 요청·측정 중 가려지면 이전 시도를 버리고 복귀 후 새로 기다린다', (
    tester,
  ) async {
    final game = _game()..next();
    await tester.pump(_ms(2000));
    game.signalPresented(game.attempt);
    await tester.pump(_ms(301));
    game
      ..pointerDown(1)
      ..release(1)
      ..next();
    for (final stage in [
      ReactionPhase.waiting,
      ReactionPhase.signalRequested,
      ReactionPhase.measuring,
    ]) {
      if (stage != ReactionPhase.waiting) {
        await tester.pump(_ms(2000));
      }
      final stale = game.attempt;
      if (stage == ReactionPhase.measuring) {
        game.signalPresented(stale);
      }
      expect(game.phase, stage);
      game.setActive(false);
      await tester.pump(_ms(8000));
      game.signalPresented(stale);
      expect(game.phase, ReactionPhase.paused);
      game.setActive(true);
      await tester.pump(_ms(1999));
      expect(game.phase, ReactionPhase.waiting);
      await tester.pump(_ms(1));
      game.signalPresented(stale);
      expect(game.phase, ReactionPhase.signalRequested);
      expect(game.step, 2);
      expect(game.records, [_ms(301)]);
      game
        ..pointerDown(1)
        ..release(1)
        ..next();
    }
    game.dispose();
  });

  testWidgets('5회 원본으로 평균과 최단을 계산하고 다시 한 판에서만 기록을 비운다', (
    tester,
  ) async {
    final game = _game(timing: ReactionTiming.aligned);
    expect(game.averageMs, isNull);
    expect(game.bestMs, isNull);
    const micros = [100499, 100499, 100499, 100499, 100505];
    for (final (index, value) in micros.indexed) {
      game
        ..next()
        ..next();
      expect(game.step, index + 1);
      await tester.pump(_ms(2000));
      final start = _ms(5000 * game.attempt);
      game.signalPresented(game.attempt, alignedTime: start);
      game.pointerDown(
        1,
        alignedTime: start + Duration(microseconds: value),
      );
      game.release(1);
      expect(game.step, index + 1);
      expect(game.records.length, index + 1);
    }
    game
      ..next()
      ..setActive(false)
      ..setActive(true);
    expect(game.phase, ReactionPhase.complete);
    expect(game.records.map((d) => d.inMicroseconds), micros);
    expect(game.records.map(ReactionMeasurement.milliseconds), [
      100,
      100,
      100,
      100,
      101,
    ]);
    expect(game.averageMs, 101);
    expect(game.bestMs, 100);
    game.restart();
    expect(game.records, isEmpty);
    expect(game.step, 1);
    expect(game.phase, ReactionPhase.waiting);
    await tester.pump(_ms(2000));
    expect(game.phase, ReactionPhase.signalRequested);
  });

  testWidgets('재시작과 종료 후에 도착한 표시 콜백은 측정을 시작하지 않는다', (tester) async {
    var updates = 0;
    final game = _game(onChanged: () => updates++)..next();
    await tester.pump(_ms(2000));
    final old = game.attempt;
    game.restart();
    await tester.pump(_ms(2000));
    final current = game.attempt;
    game.signalPresented(old);
    expect(game.phase, ReactionPhase.signalRequested);
    final before = updates;
    game.dispose();
    game
      ..signalPresented(current)
      ..pointerDown(1)
      ..release(1)
      ..restart();
    await tester.pump(_ms(5000));
    expect(updates, before);
  });
}
