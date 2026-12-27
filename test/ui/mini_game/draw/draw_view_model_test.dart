import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';

class _FixedRandom extends Fake implements Random {
  _FixedRandom(this.indices);
  final List<int> indices;
  final bounds = <int>[];

  @override
  int nextInt(int max) {
    final index = indices[bounds.length];
    bounds.add(max);
    expect(index, inInclusiveRange(0, max - 1));
    return index;
  }
}

ProviderContainer _container(_FixedRandom random) {
  final app = ProviderContainer(
    overrides: [drawRandomProvider.overrideWithValue(random)],
  );
  addTearDown(app.dispose);
  return app;
}

void main() {
  final wheel = drawViewModelProvider(DrawGame.wheel);
  final balls = drawViewModelProvider(DrawGame.balls);

  test('같은 앱에서는 게임별 입력 목록과 배수만 남고 화면을 나가면 결과와 제외 기록은 비운다', () async {
    final app = _container(_FixedRandom([0, 1]));
    final firstWheel = app.listen(wheel, (_, _) {});
    final firstBalls = app.listen(balls, (_, _) {});
    final a = app.read(wheel.notifier)
      ..setEntries(['가', '나'], multipliers: [3, 1])
      ..start();
    final b = app.read(balls.notifier)
      ..setEntries(['김', '김', '이'])
      ..start();
    a.settle(firstWheel.read().runId);
    b.settle(firstBalls.read().runId);
    expect(firstBalls.read().history, [1]);
    firstWheel.close();
    firstBalls.close();
    await app.pump();
    expect(app.exists(wheel), isFalse);
    expect(app.exists(balls), isFalse);
    final w = app.listen(wheel, (_, _) {});
    final d = app.listen(balls, (_, _) {});
    expect(w.read().entries, ['가', '나']);
    expect(w.read().multipliers, [3, 1]);
    expect(w.read().winnerId, isNull);
    expect(d.read().entries, ['김', '김', '이']);
    expect(d.read().history, isEmpty);
    expect(d.read().candidates, [0, 1, 2]);
    expect(d.read().winnerId, isNull);
  });

  test('앱을 다시 시작하면 이전 앱의 두 게임 설정이 모두 사라진다', () {
    final first = ProviderContainer();
    for (final provider in [wheel, balls]) {
      first.listen(provider, (_, _) {});
      first.read(provider.notifier).setEntries(['가', '나']);
    }
    first.dispose();
    final next = _container(_FixedRandom([]));
    for (final provider in [wheel, balls]) {
      final fresh = next.listen(provider, (_, _) {}).read();
      expect(fresh.entries, isEmpty);
      expect(fresh.multipliers, isEmpty);
      expect(fresh.candidates, isEmpty);
    }
  });

  test('수정은 즉시 유지되고 전체 지우기는 해당 게임만 비운다', () async {
    final app = _container(_FixedRandom([]));
    final a = app.listen(wheel, (_, _) {});
    final b = app.listen(balls, (_, _) {});
    app.read(wheel.notifier)
      ..setEntries(['가', '나'], multipliers: [1, 2])
      ..setEntries(['다', '라']);
    app.read(balls.notifier)
      ..setEntries(['민지', '준호'])
      ..setEntries([]);
    a.close();
    b.close();
    await app.pump();
    expect(app.read(wheel).entries, ['다', '라']);
    expect(app.read(wheel).multipliers, [1, 2]);
    expect(app.read(balls).entries, isEmpty);
  });

  for (final (game, count, limit) in [
    (DrawGame.wheel, 8, 6),
    (DrawGame.balls, 16, 6),
  ]) {
    test('$game 글자 수만 제한하고 항목 개수는 제한하지 않는다', () {
      final text = '👨‍👩‍👧‍👦' * limit;
      final parsed = validateDrawEntries(game, [
        '  $text  ',
        '  가 나   ',
      ]);
      expect(parsed.error, isNull);
      expect(parsed.entries, [text, '가 나']);
      for (final size in [0, 1, count, count + 1, 100]) {
        final result = validateDrawEntries(
          game,
          List.filled(size, '동명'),
        );
        expect(result.error, isNull);
        expect(result.entries, hasLength(size));
      }
      expect(drawEntryError(game, '  $text  '), isNull);
      expect(drawEntryError(game, '$text나'), contains('$limit자'));
      final long = validateDrawEntries(game, ['가', '$text나']);
      expect(long.error, contains('2번째'));
      expect(long.error, contains('$limit자'));
      expect(long.error, isNot(contains(text)));
    });

    test('$game 단일 입력과 목록 모두 빈 값·개행을 거부한다', () {
      for (final raw in [
        '',
        ' \t ',
        '가\n나',
        '\r가',
        '가\n',
        '가\r\n나',
        '가\u2028나',
      ]) {
        expect(drawEntryError(game, raw), isNotNull);
        final parsed = validateDrawEntries(game, ['가', raw, '다']);
        expect(parsed.error, contains('2번째'));
        expect(parsed.entries, isEmpty);
      }
    });

    test('$game 연타, 설정 변경과 다른 실행의 완료 콜백을 무시한다', () {
      final random = _FixedRandom([1, 0]);
      final app = _container(random);
      final provider = drawViewModelProvider(game);
      final sub = app.listen(provider, (_, _) {});
      final model = app.read(provider.notifier);
      expect(sub.read().phase, DrawPhase.ready);
      expect(model.start(), isFalse);
      expect(random.bounds, isEmpty);
      model.setEntries(['첫째', '둘째']);
      expect(model.start(), isTrue);
      final first = sub.read();
      expect(first.phase, DrawPhase.running);
      expect(first.winnerId, 1);
      expect(first.candidates, [0, 1]);
      expect(first.history, isEmpty);
      expect(model.start(), isFalse);
      model
        ..setEntries(['다', '라'])
        ..reset()
        ..settle(first.runId + 1);
      expect(sub.read(), same(first));
      model.settle(first.runId);
      final settled = sub.read();
      expect(settled.phase, DrawPhase.settled);
      expect(settled.winnerId, 1);
      model.settle(first.runId);
      expect(sub.read(), same(settled));
      expect(model.start(), isTrue);
      model.settle(first.runId);
      expect(sub.read().phase, DrawPhase.running);
      expect(sub.read().winnerId, 0);
      model.settle(sub.read().runId);
      expect(random.bounds, [2, game == DrawGame.wheel ? 2 : 1]);
    });

    test('$game 퇴장 후 명단만 남고 늦은 콜백이 무시된다', () async {
      final app = _container(_FixedRandom([0, 0]));
      final provider = drawViewModelProvider(game);
      final sub = app.listen(provider, (_, _) {});
      final old = app.read(provider.notifier)
        ..setEntries(['새 이름', '다음'])
        ..start();
      old.settle(sub.read().runId);
      old.start();
      final id = sub.read().runId;
      sub.close();
      await app.pump();
      expect(app.exists(provider), isFalse);
      final fresh = app.listen(provider, (_, _) {});
      old.settle(id);
      expect(old.start(), isFalse);
      expect(fresh.read().entries, ['새 이름', '다음']);
      expect(fresh.read().winnerId, isNull);
      expect(fresh.read().history, isEmpty);
      expect(fresh.read().phase, DrawPhase.ready);
    });
  }

  test('돌림판은 모든 칸을 매번 후보로 두고 항목 변경 때 당첨 표시만 초기화한다', () {
    final random = _FixedRandom([7, 7]);
    final app = _container(random);
    final sub = app.listen(wheel, (_, _) {});
    final model = app.read(wheel.notifier);
    expect(sub.read().entries, isEmpty);
    final names = List.generate(8, (i) => '항목 $i');
    model.setEntries(names);
    names[7] = '바뀜';
    for (var i = 0; i < 2; i++) {
      expect(model.start(), isTrue);
      model.settle(sub.read().runId);
      expect(sub.read().display(sub.read().winnerId!), '항목 7');
      expect(sub.read().candidates, hasLength(8));
      expect(sub.read().history, isEmpty);
    }
    final settled = sub.read();
    model.setEntries(settled.entries);
    expect(sub.read(), same(settled));
    model.setEntries(['하나']);
    expect(sub.read().entries, ['하나']);
    expect(sub.read().winnerId, isNull);
    expect(random.bounds, [8, 8]);
  });

  test('동명이인도 각각 한 번씩 뽑고 당첨 ID를 항상 제외한다', () {
    final random = _FixedRandom([2, 0, 0]);
    final app = _container(random);
    final sub = app.listen(balls, (_, _) {});
    final model = app.read(balls.notifier);
    expect(sub.read().entries, isEmpty);
    model.setEntries(['민지', '준호', '민지']);
    expect(sub.read().labels, {0: '민지 1', 1: '준호', 2: '민지 2'});
    model.start();
    model.settle(sub.read().runId);
    expect(sub.read().candidates, [0, 1]);
    model.start();
    model.settle(sub.read().runId);
    expect(sub.read().history, [2, 0]);
    expect(sub.read().candidates, [1]);
    model.start();
    model.settle(sub.read().runId);
    expect(sub.read().history, [2, 0, 1]);
    expect(sub.read().exhausted, isTrue);
    expect(model.start(), isFalse);
    expect(random.bounds, [3, 2, 1]);
    model.reset();
    expect(sub.read().entries, ['민지', '준호', '민지']);
    expect(sub.read().history, isEmpty);
    expect(sub.read().candidates, [0, 1, 2]);
    model.setEntries(['민지', '민지', '민지 1']);
    expect(sub.read().labels.values.toSet(), hasLength(3));
  });

  test('이름의 추가·편집·삭제에만 내역을 비우고 잘못된 초안은 반영하지 않는다', () {
    final app = _container(_FixedRandom([0, 0, 0]));
    final sub = app.listen(balls, (_, _) {});
    final model = app.read(balls.notifier);
    model.setEntries(['가', '나']);
    for (final names in [
      ['가', '나', '다'],
      ['가', '나', '라'],
      ['나', '라'],
    ]) {
      model.start();
      model.settle(sub.read().runId);
      final settled = sub.read();
      model.setEntries(
        settled.entries.map((name) => ' $name ').toList(),
      );
      model.setEntries(['가나다라마바사', '둘']);
      model.setEntries(['가', '나\n다']);
      model.setEntries(['가', '  ']);
      expect(sub.read(), same(settled));
      expect(sub.read().history, [0]);
      model.setEntries(names);
      expect(sub.read().entries, names);
      expect(sub.read().history, isEmpty);
      expect(sub.read().winnerId, isNull);
      expect(sub.read().candidates, hasLength(names.length));
    }
  });

  test('16명을 모두 뽑을 때 후보 수가 하나씩 감소하고 재시작은 전체를 복원한다', () {
    final indices = List.generate(16, (i) => 15 - i);
    final random = _FixedRandom(indices);
    final app = _container(random);
    final sub = app.listen(balls, (_, _) {});
    final model = app.read(balls.notifier)
      ..setEntries(List.generate(16, (i) => '학생${i + 1}'));
    for (final i in indices) {
      expect(model.start(), isTrue);
      expect(sub.read().candidates, hasLength(i + 1));
      model.settle(sub.read().runId);
      expect(sub.read().history.last, i);
      expect(sub.read().candidates, hasLength(i));
    }
    expect(random.bounds, indices.map((i) => i + 1));
    expect(sub.read().history, indices);
    expect(() => sub.read().history.clear(), throwsUnsupportedError);
    expect(model.start(), isFalse);
    model.reset();
    expect(sub.read().candidates, hasLength(16));
    expect(sub.read().display(15), '학생16');
    expect(sub.read().history, isEmpty);
    expect(sub.read().winnerId, isNull);
  });
}
