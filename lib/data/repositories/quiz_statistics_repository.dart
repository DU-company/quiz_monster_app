import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/exception/quiz_statistics_exception.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';

final quizStatisticsRepositoryProvider = Provider(
  (ref) => QuizStatisticsRepository(
    ref.read(quizStatisticsDataSourceProvider),
  ),
);

class QuizStatisticsRepository {
  final QuizStatisticsDataSource dataSource;

  QuizStatisticsRepository(this.dataSource);

  Future<void> recordStart(int quizId) =>
      _record(() => dataSource.recordStart(quizId));

  Future<void> recordMiniGameStart(MiniGameKey game) =>
      _record(() => dataSource.recordMiniGameStart(game));

  Future<void> _record(Future<void> Function() send) async {
    try {
      await send().timeout(const Duration(seconds: 10));
    } catch (_) {
      throw QuizStatisticsException();
    }
  }
}
