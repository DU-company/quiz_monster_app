import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/wheel_weights.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_motion.dart';

class _Tickets extends Fake implements Random {
  int next = 0;
  @override
  int nextInt(int max) {
    expect(max, 7);
    return next++;
  }
}

void main() {
  test('배수를 정확히 합산하고 화면용 확률만 소수 첫째 자리로 반올림한다', () {
    expect(WheelWeights.percent(2, 5), '40%');
    expect(WheelWeights.percent(1, 5), '20%');
    expect(WheelWeights.percent(2, 7), '28.6%');
    expect(WheelWeights.percent(1, 7), '14.3%');
    expect(WheelWeights.valid([19, 1], 2), isTrue);
    expect(WheelWeights.valid([20, 1], 2), isTrue);
    expect(WheelWeights.valid([38, 2], 2), isTrue);
    expect(WheelWeights.valid([0, 0], 2), isFalse);
    expect(WheelWeights.valid([1, 2], 3), isFalse);
  });

  test('배수의 합을 추첨 범위로 쓰고 퍼센트 반올림과 무관하게 칸 각도와 일치한다', () {
    final random = _Tickets();
    final app = ProviderContainer(
      overrides: [drawRandomProvider.overrideWithValue(random)],
    );
    addTearDown(app.dispose);
    final provider = drawViewModelProvider(DrawGame.wheel);
    final sub = app.listen(provider, (_, _) {});
    final model = app.read(provider.notifier);
    const weights = [2, 1, 1, 1, 1, 1];
    const entries = ['가', '나', '다', '라', '마', '바'];
    model.setEntries(entries);
    final original = sub.read();
    expect(original.multipliers, List.filled(6, 1));
    model.setEntries(entries, multipliers: [99, 1]);
    model.setEntries(entries, multipliers: [0, 1, 1, 1, 1, 1]);
    expect(sub.read(), same(original));
    final mutable = [...weights];
    model.setEntries(entries, multipliers: mutable);
    mutable[0] = 9;
    final wins = List.filled(weights.length, 0);
    final layout = WheelLayout(weights);
    for (var i = 0; i < 7; i++) {
      expect(model.start(), isTrue);
      model.setEntries(entries, multipliers: List.filled(6, 1));
      expect(sub.read().multipliers, weights);
      model.settle(sub.read().runId);
      wins[sub.read().winnerId!]++;
    }
    expect(wins, weights);
    for (final (i, cell) in layout.sectors.indexed) {
      expect(cell.sweep / (2 * pi), closeTo(weights[i] / 7, 1e-9));
    }
    model.setEntries(['가', '나', '다', '라', '마', '수정']);
    model.reset();
    expect(sub.read().multipliers, weights);
  });

  test('아주 좁은 칸에서도 마지막 반동은 경계를 넘지 않고 포인터와 틱이 같은 각도에서 반응한다', () {
    final random = Random(24);
    var rebounds = 0;
    for (final values in [
      [95, 5],
      [1, 10000],
      [1],
      [5, 10, 15, 20, 50],
      [5, 5, 5, 5, 5, 5, 5, 65],
    ]) {
      final layout = WheelLayout(values);
      for (var i = 0; i < 150; i++) {
        final winner = i % values.length;
        final sector = layout.sectors[winner];
        final spin = WheelSpin(
          random: random,
          layout: layout,
          winner: winner,
          previousAngle: random.nextDouble() * 2 * pi,
        );
        expect(spin.hitsAt(0), 0);
        expect(spin.pointerAt(1), 0);
        expect(spin.angleAt(1) - spin.angleAt(.8), greaterThan(.12));
        expect(
          spin.angleAt(.05) - spin.start,
          lessThan(spin.angleAt(.15) - spin.angleAt(.10)),
        );
        var moved = false;
        for (var tick = 1; tick <= 300; tick++) {
          final t = tick / 300;
          if (spin.pointerAt(t).abs() > .05) moved = true;
          if (spin.angleAt(t) > spin.end + 1e-6 || tick == 300) {
            final offset =
                (-spin.angleAt(t) - sector.start) % (2 * pi);
            expect(offset, inExclusiveRange(0, sector.sweep));
          }
        }
        expect(moved, isTrue);
        if (spin.angleAt(.965) > spin.end) rebounds++;
        expect(
          spin.hitsAt(1),
          greaterThanOrEqualTo(4 * layout.pegs.length),
        );
      }
    }
    expect(rebounds, greaterThan(0));
  });
}
