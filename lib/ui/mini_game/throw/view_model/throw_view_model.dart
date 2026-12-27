import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_start_statistics_provider.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';

final throwRandomProvider = Provider<Random>((ref) => Random());
final throwViewModelProvider = NotifierProvider.autoDispose.family(
  ThrowViewModel.new,
);

class ThrowViewModel extends Notifier<ThrowState> {
  ThrowViewModel(this.game);

  final ThrowGame game;

  // 준비 화면은 난수를 소비하지 않는다.
  static const _dicePreview = [5, 3, 1, 4, 2, 6];

  @override
  ThrowState build() => switch (game) {
    ThrowGame.dice => const ThrowState.ready([5, 3]),
    ThrowGame.yut => const ThrowState.ready([1, 0, 1, 0]),
  };

  bool get _canEdit =>
      ref.mounted && state.phase != ThrowPhase.rolling;

  void setCount(int count) {
    if (!_canEdit ||
        game != ThrowGame.dice ||
        count < 1 ||
        count > _dicePreview.length ||
        count == state.faces.length) {
      return;
    }
    state = ThrowState.ready(
      List<int>.unmodifiable(_dicePreview.take(count)),
      rollId: state.rollId,
    );
  }

  bool roll() {
    if (!_canEdit) return false;
    final random = ref.read(throwRandomProvider);
    final faces = List<int>.generate(
      state.faces.length,
      (_) => game == ThrowGame.dice
          ? random.nextInt(6) + 1
          : random.nextInt(2),
    );
    state = ThrowState(
      phase: ThrowPhase.rolling,
      faces: List<int>.unmodifiable(faces),
      previousFaces: state.faces,
      rollId: state.rollId + 1,
    );
    ref
        .read(quizStartStatisticsProvider.notifier)
        .recordMiniGameStart(switch (game) {
          ThrowGame.dice => MiniGameKey.dice,
          ThrowGame.yut => MiniGameKey.yut,
        });
    return true;
  }

  // 종료된 화면이나 이전 던지기의 애니메이션 콜백은 무시한다.
  void settle(int rollId) {
    if (!ref.mounted ||
        state.phase != ThrowPhase.rolling ||
        state.rollId != rollId) {
      return;
    }
    state = ThrowState(
      phase: ThrowPhase.settled,
      faces: state.faces,
      previousFaces: state.previousFaces,
      rollId: rollId,
    );
  }
}
