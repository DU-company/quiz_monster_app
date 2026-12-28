import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/service/supabase_provider.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final quizStatisticsDataSourceProvider =
    Provider<QuizStatisticsDataSource>(
      (ref) => kDebugMode
          ? const _DisabledStatisticsDataSource()
          : SupabaseQuizStatisticsDataSource(
              ref.read(supabaseProvider),
            ),
    );

abstract class QuizStatisticsDataSource {
  // 통계 API 전송
  Future<void> recordStart(int quizId);
  Future<void> recordMiniGameStart(MiniGameKey game);
}

class _DisabledStatisticsDataSource
    implements QuizStatisticsDataSource {
  const _DisabledStatisticsDataSource();

  @override
  Future<void> recordStart(int quizId) async {}

  @override
  Future<void> recordMiniGameStart(MiniGameKey game) async {}
}

class SupabaseQuizStatisticsDataSource
    implements QuizStatisticsDataSource {
  final SupabaseClient client;

  SupabaseQuizStatisticsDataSource(this.client);

  // 통계 API 전송
  @override
  Future<void> recordStart(int quizId) async {
    // 통계 API 전송
    await client.rpc(
      'record_quiz_start',
      params: {'p_quiz_id': quizId},
    );
  }

  @override
  Future<void> recordMiniGameStart(MiniGameKey game) async {
    await client.rpc(
      'record_mini_game_start',
      params: {'p_game_key': game.rpcKey},
    );
  }
}
