import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/mini_game/throw_model.dart';

class _FixedRandom implements Random {
  _FixedRandom(this.values);

  final List<int> values;
  final bounds = <int>[];

  @override
  int nextInt(int max) {
    final value = values[bounds.length];
    bounds.add(max);
    expect(value, inInclusiveRange(0, max - 1));
    return value;
  }

  @override
  bool nextBool() => throw UnsupportedError('nextBool');

  @override
  double nextDouble() => throw UnsupportedError('nextDouble');
}

ProviderContainer _container(_FixedRandom random) {
  final container = ProviderContainer(
    overrides: [throwRandomProvider.overrideWithValue(random)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  final dice = throwModelProvider(ThrowGame.dice);
  final yut = throwModelProvider(ThrowGame.yut);

  test('설정과 미리보기는 난수를 쓰지 않고 각 게임에 독립적이다', () {
    final random = _FixedRandom([]);
    final app = _container(random);
    final diceState = app.listen(dice, (_, _) {});
    final yutState = app.listen(yut, (_, _) {});
    final diceModel = app.read(dice.notifier);
    final yutModel = app.read(yut.notifier);

    expect(diceState.read().phase, ThrowPhase.ready);
    expect(diceState.read().faces, [5, 3]);
    expect(yutState.read().phase, ThrowPhase.ready);
    expect(yutState.read().faces, [1, 0, 1, 0]);
    expect(yutState.read().backDo, isTrue);

    diceModel.setCount(0);
    diceModel.setCount(7);
    diceModel.setBackDo(false);
    yutModel.setCount(2);
    expect(diceState.read().faces.length, 2);
    expect(diceState.read().backDo, isTrue);
    expect(yutState.read().faces.length, 4);

    for (var count = 1; count <= 6; count++) {
      diceModel.setCount(count);
      expect(diceState.read().faces.length, count);
      expect(diceState.read().previousFaces, diceState.read().faces);
      expect(diceState.read().phase, ThrowPhase.ready);
    }
    yutModel.setBackDo(false);
    expect(yutState.read().backDo, isFalse);
    expect(random.bounds, isEmpty);
  });

  test('주사위 1개는 각 윗면이 합계이고 6개는 각각 독립 추출한다', () {
    final allFaces = [0, 1, 2, 3, 4, 5];
    final random = _FixedRandom([
      ...allFaces,
      ...allFaces,
      ...List.filled(6, 5),
    ]);
    final app = _container(random);
    final sub = app.listen(dice, (_, _) {});
    final model = app.read(dice.notifier)..setCount(1);
    for (var face = 1; face <= 6; face++) {
      expect(model.roll(), isTrue);
      model.settle(sub.read().rollId);
      expect(sub.read().faces, [face]);
      expect(sub.read().sum, face);
    }

    model.setCount(6);
    expect(sub.read().phase, ThrowPhase.ready);
    model.roll();
    model.settle(sub.read().rollId);
    expect(sub.read().faces, [1, 2, 3, 4, 5, 6]);
    expect(sub.read().sum, 21);
    final first = sub.read();
    model.roll();
    expect(sub.read().previousFaces, same(first.faces));
    model.settle(sub.read().rollId);
    expect(sub.read().faces.length, 6);
    expect(sub.read().sum, 36);
    expect(random.bounds, List.filled(18, 6));
  });

  test('연타·설정 변경·중복 및 이전 실행의 정착 콜백을 무시한다', () {
    final random = _FixedRandom([1, 3, 2, 4]);
    final app = _container(random);
    final sub = app.listen(dice, (_, _) {});
    final model = app.read(dice.notifier);
    expect(model.roll(), isTrue);
    final rolling = sub.read();
    expect(rolling.phase, ThrowPhase.rolling);
    expect(rolling.faces, [2, 4]);
    expect(rolling.previousFaces, [5, 3]);
    expect(() => rolling.faces.first = 6, throwsUnsupportedError);
    for (var i = 0; i < 10; i++) {
      expect(model.roll(), isFalse);
      model.setCount(6);
    }
    model.settle(rolling.rollId + 1);
    expect(sub.read(), same(rolling));
    expect(random.bounds, [6, 6]);

    model.settle(rolling.rollId);
    final settled = sub.read();
    expect(settled.phase, ThrowPhase.settled);
    expect(settled.faces, same(rolling.faces));
    model.settle(rolling.rollId);
    expect(sub.read(), same(settled));

    expect(model.roll(), isTrue);
    final next = sub.read();
    model.settle(rolling.rollId);
    expect(sub.read(), same(next));
    expect(next.phase, ThrowPhase.rolling);
    model.settle(next.rollId);
    expect(sub.read().faces, [3, 5]);
    expect(sub.read().phase, ThrowPhase.settled);
  });

  const labels = [
    '모',
    '도',
    '도',
    '개',
    '도',
    '개',
    '개',
    '걸',
    '도',
    '개',
    '개',
    '걸',
    '개',
    '걸',
    '걸',
    '윷',
  ];
  const guidance = {
    '모': '다섯 칸 앞으로',
    '도': '한 칸 앞으로',
    '빽도': '한 칸 뒤로',
    '개': '두 칸 앞으로',
    '걸': '세 칸 앞으로',
    '윷': '네 칸 앞으로',
  };

  for (final backDo in [true, false]) {
    for (var mask = 0; mask < labels.length; mask++) {
      final faces = List.generate(4, (index) => (mask >> index) & 1);
      final label = backDo && mask == 1 ? '빽도' : labels[mask];
      test('윷 $faces · 빽도 $backDo → $label', () {
        final random = _FixedRandom(faces);
        final app = _container(random);
        final sub = app.listen(yut, (_, _) {});
        final model = app.read(yut.notifier)..setBackDo(backDo);
        expect(model.roll(), isTrue);
        model.setBackDo(!backDo);
        expect(model.roll(), isFalse);
        model.settle(sub.read().rollId);
        final result = sub.read();
        expect(result.phase, ThrowPhase.settled);
        expect(result.faces, faces);
        expect(result.backDo, backDo);
        expect(result.yutResult.label, label);
        expect(result.yutResult.guidance, guidance[label]);
        expect(
          result.yutResult.extraTurn,
          label == '모' || label == '윷',
        );
        expect(random.bounds, [2, 2, 2, 2]);
      });
    }
  }

  test('빽도 설정 변경은 판정을 초기화하고 재실행은 설정을 유지한다', () {
    final app = _container(_FixedRandom([1, 0, 0, 0, 1, 0, 0, 0]));
    final sub = app.listen(yut, (_, _) {});
    final model = app.read(yut.notifier)..roll();
    model.settle(sub.read().rollId);
    expect(sub.read().yutResult.label, '빽도');
    model.setBackDo(false);
    expect(sub.read().phase, ThrowPhase.ready);
    model.roll();
    model.settle(sub.read().rollId);
    expect(sub.read().yutResult.label, '도');
  });

  for (final game in ThrowGame.values) {
    test('$game 퇴장 후 늦게 도착한 콜백이 새 화면을 변경하지 않는다', () async {
      final app = _container(_FixedRandom(List.filled(8, 0)));
      final provider = throwModelProvider(game);
      final old = app.listen(provider, (_, _) {});
      final model = app.read(provider.notifier);
      model.setCount(1);
      model.setBackDo(false);
      model.roll();
      final rollId = old.read().rollId;
      old.close();
      await app.pump();

      final fresh = app.listen(provider, (_, _) {});
      expect(fresh.read().phase, ThrowPhase.ready);
      expect(fresh.read().backDo, isTrue);
      expect(
        fresh.read().faces.length,
        game == ThrowGame.dice ? 2 : 4,
      );
      app.read(provider.notifier).roll();
      model.settle(rollId);
      expect(fresh.read().phase, ThrowPhase.rolling);
    });
  }
}
