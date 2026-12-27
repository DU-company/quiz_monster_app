import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:quiz_monster/data/repositories/quiz_statistics_repository.dart';

final quizStartStatisticsProvider =
    NotifierProvider<QuizStartStatistics, void>(
      QuizStartStatistics.new,
    );

class QuizStartStatistics extends Notifier<void> {
  @override
  void build() {}

  QuizStatisticsRepository get _repository =>
      ref.read(quizStatisticsRepositoryProvider);

  void recordSelectedQuiz() {
    unawaited(
      _send(() async {
        final quizId = ref.read(selectedQuizProvider)?.id;
        if (quizId != null) await _repository.recordStart(quizId);
      }),
    );
  }

  void recordMiniGameStart(MiniGameKey game) {
    unawaited(_send(() => _repository.recordMiniGameStart(game)));
  }

  // 통계 준비·전송 실패로 게임을 막지 않는다. 늦은 응답은 중복 집계 방지를 위해 재시도하지 않는다.
  Future<void> _send(Future<void> Function() send) async {
    try {
      await send();
    } catch (_) {
      // 통계 전송은 한 번만 시도한다.
    }
  }
}
