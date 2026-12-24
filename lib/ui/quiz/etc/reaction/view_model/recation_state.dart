class ReactionState {
  final int? startTime;
  final int currentStep;
  final String result;
  final List<int> resultList;
  final bool isGreen;

  bool get isComplete => currentStep == 5 && resultList.length == 5;

  ReactionState({
    this.startTime,
    this.currentStep = 1,
    this.result = '',
    this.resultList = const [],
    this.isGreen = false,
  });

  ReactionState copyWith({
    required int? startTime,
    int? currentStep,
    String? result,
    List<int>? resultList,
    bool? isGreen,
  }) {
    return ReactionState(
      startTime: startTime,
      currentStep: currentStep ?? this.currentStep,
      result: result ?? this.result,
      resultList: resultList ?? this.resultList,
      isGreen: isGreen ?? this.isGreen,
    );
  }
}
