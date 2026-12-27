import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/exception/quiz_exception.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/models/pagination_params.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_state.dart';

final quizRepositorProvider = Provider((ref) {
  final quizDataSource = ref.read(quizDataSourceProvider);
  return QuizRepository(quizDataSource);
});

class QuizRepository {
  final QuizDataSource quizDataSource;

  QuizRepository(this.quizDataSource);

  // 주제별 목록 아이콘과 별개로 모든 라이어 게임에서 쓰는 역할 표시용 가면.
  String? get liarMaskUrl => quizDataSource.iconUrl(
    'b0e56143-3129-419b-afa7-c1404b713aae.svg',
  );

  Future<PaginationSuccess<QuizModel>> getQuiz() async {
    try {
      final resp = await quizDataSource.fetchQuiz();
      final items = resp
          .where((entity) => entity.gameType != null)
          .map(
            (entity) => QuizModel.fromEntity(
              entity,
              iconUrl: quizDataSource.iconUrl(entity.iconPath),
            ),
          )
          .toList();
      return PaginationSuccess(items: items);
    } catch (e) {
      throw QuizException();
    }
  }

  Future<QuizDetailSuccess> getQuizDetails({
    required QuizModel quiz,
    required int qid,
    required int take,
    required int? level,
  }) async {
    try {
      final type = quiz.type;
      if (type == null) {
        throw QuizDataException('지원하지 않는 퀴즈: ${quiz.id}');
      }
      if (type == QuizType.fly || type == QuizType.reaction) {
        return QuizDetailSuccess(quiz: quiz, items: const []);
      }
      final params = PaginationParams(
        p_qid: qid,
        p_take: take,
        p_level: level,
      );
      final entities = await quizDataSource.fetchQuizDetails(params);
      final items = entities
          .map((entity) => QuizDetailModel.fromEntity(quiz, entity))
          .toList();
      return QuizDetailSuccess(quiz: quiz, items: items);
    } catch (e) {
      throw QuizItemException();
    }
  }
}
