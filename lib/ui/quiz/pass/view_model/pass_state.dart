class PassState {
  final int passCount;
  final List<String> passedWords;
  final List<String> correctWords;
  final bool didDrink;
  final int itemCount;
  final bool advancing;
  final bool timedOut;

  bool get exhausted =>
      itemCount > 0 &&
      correctWords.length + passedWords.length >= itemCount;
  bool get finished => timedOut || exhausted;

  PassState({
    this.passCount = 3,
    this.passedWords = const [],
    this.correctWords = const [],
    this.didDrink = false,
    this.itemCount = 30,
    this.advancing = false,
    this.timedOut = false,
  });

  PassState copyWith({
    int? passCount,
    List<String>? passedWords,
    List<String>? correctWords,
    bool? didDrink,
    int? itemCount,
    bool? advancing,
    bool? timedOut,
  }) {
    return PassState(
      passCount: passCount ?? this.passCount,
      passedWords: passedWords ?? this.passedWords,
      correctWords: correctWords ?? this.correctWords,
      didDrink: didDrink ?? this.didDrink,
      itemCount: itemCount ?? this.itemCount,
      advancing: advancing ?? this.advancing,
      timedOut: timedOut ?? this.timedOut,
    );
  }
}
