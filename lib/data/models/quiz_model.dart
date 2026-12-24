import 'package:quiz_monster/data/entities/quiz_entity.dart';

/// 카테고리 표시 정보와 해석된 진행 타입 및 목록 그룹을 담는 화면용 모델.
class QuizModel {
  final int id;
  final String title;
  final String desc;
  final QuizPlayMode? playMode;
  final int? minPlayers;
  final List<String> instructions;
  final ({String question, String answer})? example;
  final String subTitle;
  final String? iconUrl;
  final QuizType? type;
  final QuizGroup group;

  const QuizModel({
    required this.id,
    required this.title,
    required this.subTitle,
    this.iconUrl,
    required this.desc,
    this.playMode,
    this.minPlayers,
    this.instructions = const [],
    this.example,
    required this.type,
    required this.group,
  });

  factory QuizModel.fromEntity(QuizEntity entity, {String? iconUrl}) {
    final guide = entity.guide;
    final question = entity.exampleQuestion?.trim() ?? '';
    final answer = entity.exampleAnswer?.trim() ?? '';
    return QuizModel(
      id: entity.id,
      title: entity.title,
      subTitle: entity.subTitle,
      iconUrl: iconUrl,
      desc: [entity.description, entity.desc, entity.subTitle]
          .whereType<String>()
          .map((text) => text.trim())
          .firstWhere((text) => text.isNotEmpty, orElse: () => ''),
      playMode: guide?.playMode,
      minPlayers: guide?.minPlayers,
      instructions: List.unmodifiable(
        (guide?.instructions ?? const <String>[])
            .map((step) => step.trim())
            .where((step) => step.isNotEmpty),
      ),
      example: question.isNotEmpty && answer.isNotEmpty
          ? (question: question, answer: answer)
          : null,
      type: entity.gameType,
      group: entity.quizGroup,
    );
  }
}
