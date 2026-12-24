import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ThrowGame { dice, yut }

enum ThrowPhase { ready, rolling, settled }

enum YutResult {
  mo('모', '다섯 칸 앞으로', extraTurn: true),
  doStep('도', '한 칸 앞으로'),
  backDo('빽도', '한 칸 뒤로'),
  gae('개', '두 칸 앞으로'),
  geol('걸', '세 칸 앞으로'),
  yut('윷', '네 칸 앞으로', extraTurn: true);

  const YutResult(
    this.label,
    this.guidance, {
    this.extraTurn = false,
  });

  final String label;
  final String guidance;
  final bool extraTurn;

  // 평평한 면은 1, 둥근 면은 0이다. 표식은 항상 첫 번째 윷에 있다.
  static YutResult judge(List<int> faces, {required bool backDo}) {
    assert(faces.length == 4 && faces.every((v) => v == 0 || v == 1));
    final flat = faces.where((face) => face == 1).length;
    return switch (flat) {
      0 => mo,
      1 when backDo && faces.first == 1 => YutResult.backDo,
      1 => doStep,
      2 => gae,
      3 => geol,
      4 => yut,
      _ => throw StateError('윷은 네 개여야 합니다.'),
    };
  }
}

class ThrowState {
  const ThrowState._({
    required this.phase,
    required this.faces,
    required this.previousFaces,
    required this.backDo,
    required this.rollId,
  });

  const ThrowState._ready(
    this.faces, {
    this.backDo = true,
    this.rollId = 0,
  }) : phase = ThrowPhase.ready,
       previousFaces = faces;

  final ThrowPhase phase;
  final List<int> faces;
  final List<int> previousFaces;
  final bool backDo;
  final int rollId;

  int get sum => faces.reduce((a, b) => a + b);
  YutResult get yutResult => YutResult.judge(faces, backDo: backDo);
}

final throwRandomProvider = Provider<Random>((ref) => Random());
final throwModelProvider = NotifierProvider.autoDispose.family(
  ThrowModel.new,
);

class ThrowModel extends Notifier<ThrowState> {
  ThrowModel(this.game);

  final ThrowGame game;

  // 준비 화면은 난수를 소비하지 않는다.
  static const _dicePreview = [5, 3, 1, 4, 2, 6];

  @override
  ThrowState build() => switch (game) {
    ThrowGame.dice => const ThrowState._ready([5, 3]),
    ThrowGame.yut => const ThrowState._ready([1, 0, 1, 0]),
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
    state = ThrowState._ready(
      List<int>.unmodifiable(_dicePreview.take(count)),
      rollId: state.rollId,
    );
  }

  void setBackDo(bool value) {
    if (!_canEdit || game != ThrowGame.yut || value == state.backDo) {
      return;
    }
    state = ThrowState._ready(
      state.faces,
      backDo: value,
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
    state = ThrowState._(
      phase: ThrowPhase.rolling,
      faces: List<int>.unmodifiable(faces),
      previousFaces: state.faces,
      backDo: state.backDo,
      rollId: state.rollId + 1,
    );
    return true;
  }

  // 종료된 화면이나 이전 던지기의 애니메이션 콜백은 무시한다.
  void settle(int rollId) {
    if (!ref.mounted ||
        state.phase != ThrowPhase.rolling ||
        state.rollId != rollId) {
      return;
    }
    state = ThrowState._(
      phase: ThrowPhase.settled,
      faces: state.faces,
      previousFaces: state.previousFaces,
      backDo: state.backDo,
      rollId: rollId,
    );
  }
}
