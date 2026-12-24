import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/repositories/quiz_repository.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_state.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

final quizDetailViewModelProvider = NotifierProvider.family
    .autoDispose((int qid) => QuizDetailViewModel(qid));

class QuizDetailViewModel extends Notifier<QuizDetailState> {
  final int qid;
  QuizDetailViewModel(this.qid);

  int _requestId = 0;
  QuizRepository get repository => ref.read(quizRepositorProvider);

  @override
  QuizDetailState build() {
    // 서버 문항만 새 판에서 교체하고 로컬 게임의 화면 내 재시작은 유지한다.
    ref.watch(
      quizRoundProvider.select((round) {
        if (round == null || round.quizId != qid) return null;
        return switch (round.type) {
          QuizType.reaction || QuizType.fly => null,
          _ => round.id,
        };
      }),
    );
    final requestId = ++_requestId;
    ref.onDispose(() => _requestId++);
    Future.microtask(() => _load(requestId));
    return QuizDetailLoading();
  }

  Future<void> getQuizDetails() async {
    if (!ref.mounted) return;
    state = QuizDetailLoading();
    await _load(++_requestId);
  }

  Future<void> _load(int requestId) async {
    if (requestId != _requestId) return;
    try {
      final quiz = ref.read(selectedQuizProvider);
      if (quiz == null || quiz.id != qid) {
        state = QuizDetailError(
          '선택한 퀴즈를 확인할 수 없습니다.\n목록에서 다시 선택해 주세요.',
        );
        return;
      }
      final round = ref.read(quizRoundProvider);
      final level = round != null && round.quizId == qid
          ? round.level
          : ref.read(levelProvider);
      final resp = await repository.getQuizDetails(
        quiz: quiz,
        qid: qid,
        take: 30,
        level: level,
      );
      if (requestId == _requestId) state = resp;
    } catch (e) {
      if (requestId == _requestId) {
        state = QuizDetailError(e.toString());
      }
    }
  }
}
