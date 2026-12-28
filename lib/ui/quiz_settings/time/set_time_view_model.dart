import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/utils/data_utils.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';

final timeViewModelProvider = NotifierProvider.autoDispose(
  () => TimeViewModel(),
);

class TimeViewModel extends Notifier<Duration> {
  bool _startConfirmed = false;

  void prepareStart() => _startConfirmed = false;

  @override
  Duration build() {
    final round = ref.read(quizRoundProvider);
    if (round?.quizId == ref.read(selectedQuizProvider)?.id &&
        round?.duration != null) {
      return round!.duration!;
    }
    return init();
  }

  Duration init() {
    final isPassQuiz =
        ref.read(selectedQuizProvider)?.type == QuizType.pass;
    state = isPassQuiz ? Duration(minutes: 3) : Duration(seconds: 5);
    return state;
  }

  void onTimeChanged(Duration duration) {
    if (!_startConfirmed) state = duration;
  }

  void onTapStart(void Function() onContinue) {
    if (_startConfirmed) return;
    if (state.inSeconds < 3) {
      DataUtils.showToast(msg: '최소 제한 시간은 3초 입니다.');
      return;
    }
    final quiz = ref.read(selectedQuizProvider);
    if (quiz == null ||
        quiz.id <= 0 ||
        quiz.type == null ||
        (quiz.type == QuizType.senseTimer &&
            state > const Duration(seconds: senseTimerMaxSeconds)) ||
        quiz.type == QuizType.liar ||
        quiz.type == QuizType.reaction) {
      return;
    }
    _startConfirmed = true;
    ref
        .read(quizRoundProvider.notifier)
        .start(
          duration: state,
          passes: quiz.type == QuizType.pass
              ? ref.read(passViewModelProvider).passCount
              : null,
          onContinue: onContinue,
        );
  }
}
