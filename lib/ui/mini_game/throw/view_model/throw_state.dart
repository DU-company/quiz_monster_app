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
  static const markedIndex = 0;

  static YutResult judge(List<int> faces) {
    assert(faces.length == 4 && faces.every((v) => v == 0 || v == 1));
    final flat = faces.where((face) => face == 1).length;
    return switch (flat) {
      0 => mo,
      1 when faces[markedIndex] == 1 => backDo,
      1 => doStep,
      2 => gae,
      3 => geol,
      4 => yut,
      _ => throw StateError('윷은 네 개여야 합니다.'),
    };
  }
}

class ThrowState {
  const ThrowState({
    required this.phase,
    required this.faces,
    required this.previousFaces,
    required this.rollId,
  });

  const ThrowState.ready(this.faces, {this.rollId = 0})
    : phase = ThrowPhase.ready,
      previousFaces = faces;

  final ThrowPhase phase;
  final List<int> faces;
  final List<int> previousFaces;
  final int rollId;

  int get sum => faces.reduce((a, b) => a + b);
  YutResult get yutResult => YutResult.judge(faces);
}
