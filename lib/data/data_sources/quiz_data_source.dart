import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/service/supabase_provider.dart';
import 'package:quiz_monster/data/entities/quiz_detail_entity.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_params.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final quizDataSourceProvider = Provider((ref) {
  final supabase = ref.read(supabaseProvider);
  return QuizDataSource(supabase);
});

class QuizDataSource {
  final SupabaseClient supabase;

  QuizDataSource(this.supabase);

  // 관리자에서 발급한 버킷 루트의 UUID v4 파일명만 허용한다.
  static final _iconFile = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
    r'[89ab][0-9a-f]{3}-[0-9a-f]{12}\.svg$',
  );

  String? iconUrl(String? path) {
    if (path == null || !_iconFile.hasMatch(path)) return null;
    return supabase.storage.from('quiz-icons').getPublicUrl(path);
  }

  Future<List<QuizEntity>> fetchQuiz() async {
    final resp = await supabase
        .from('quiz')
        .select()
        .order('priority', ascending: true)
        .order('id', ascending: true);
    return resp.map(QuizEntity.fromJson).toList();
  }

  Future<List<QuizDetailEntity>> fetchQuizDetails(
    PaginationParams params,
  ) async {
    final List<dynamic> resp;
    if (params.p_level == null) {
      /// 난이도 상관 없이 랜덤
      resp = await supabase.rpc(
        'random_pagination',
        params: params.toJson(),
      );
    } else {
      /// 난이도가 존재한다. ( 1 2 3 )
      resp = await supabase.rpc(
        'random_pagination_with_level',
        params: params.toJson(),
      );
    }
    return resp
        .map(
          (item) =>
              QuizDetailEntity.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }
}
