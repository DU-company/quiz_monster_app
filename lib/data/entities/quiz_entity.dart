import 'package:json_annotation/json_annotation.dart';

part 'quiz_entity.g.dart';

enum QuizType {
  image,
  question,
  pass,
  liar,
  fly,
  reaction,
  @JsonValue('sense_timer')
  senseTimer;

  bool get isMeasurement => this == reaction || this == senseTimer;

  bool get usesLocalContent => this == fly || isMeasurement;
}

enum QuizGroup { guess, liar, continuation, charades, speed, other }

enum QuizPlayMode { individual, team, group }

@JsonSerializable(createToJson: false)
class QuizGuideEntity {
  @JsonKey(
    name: 'play_mode',
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
  )
  final QuizPlayMode? playMode;
  @JsonKey(name: 'min_players')
  final int? minPlayers;
  final List<String> instructions;

  const QuizGuideEntity({
    this.playMode,
    this.minPlayers,
    this.instructions = const [],
  });

  factory QuizGuideEntity.fromJson(Map<String, dynamic> json) =>
      _$QuizGuideEntityFromJson(json);
}

@JsonSerializable(createToJson: false)
class QuizEntity {
  final int id;
  final String title;
  final String subTitle;
  final String desc;
  final String? description;
  @JsonKey(name: 'example_question')
  final String? exampleQuestion;
  @JsonKey(name: 'example_answer')
  final String? exampleAnswer;
  @JsonKey(name: 'quiz_guide')
  final QuizGuideEntity? guide;

  @JsonKey(name: 'icon_path', fromJson: _readIconPath)
  final String? iconPath;

  static String? _readIconPath(Object? value) =>
      value is String ? value : null;

  @JsonKey(
    name: 'game_type',
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
  )
  final QuizType? gameType;
  @JsonKey(
    name: 'quiz_group',
    defaultValue: QuizGroup.other,
    unknownEnumValue: QuizGroup.other,
  )
  final QuizGroup quizGroup;

  const QuizEntity({
    this.gameType,
    this.iconPath,
    this.description,
    this.exampleQuestion,
    this.exampleAnswer,
    this.guide,
    required this.quizGroup,
    required this.id,
    required this.title,
    required this.subTitle,
    required this.desc,
  });

  factory QuizEntity.fromJson(Map<String, dynamic> json) =>
      _$QuizEntityFromJson(json);
}
