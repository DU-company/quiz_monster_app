// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quiz_entity.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

QuizGuideEntity _$QuizGuideEntityFromJson(Map<String, dynamic> json) =>
    QuizGuideEntity(
      playMode: $enumDecodeNullable(_$QuizPlayModeEnumMap, json['play_mode'],
          unknownValue: JsonKey.nullForUndefinedEnumValue),
      minPlayers: (json['min_players'] as num?)?.toInt(),
      instructions: (json['instructions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
    );

const _$QuizPlayModeEnumMap = {
  QuizPlayMode.individual: 'individual',
  QuizPlayMode.team: 'team',
  QuizPlayMode.group: 'group',
};

QuizEntity _$QuizEntityFromJson(Map<String, dynamic> json) => QuizEntity(
      gameType: $enumDecodeNullable(_$QuizTypeEnumMap, json['game_type'],
          unknownValue: JsonKey.nullForUndefinedEnumValue),
      iconPath: QuizEntity._readIconPath(json['icon_path']),
      description: json['description'] as String?,
      exampleQuestion: json['example_question'] as String?,
      exampleAnswer: json['example_answer'] as String?,
      guide: json['quiz_guide'] == null
          ? null
          : QuizGuideEntity.fromJson(
              json['quiz_guide'] as Map<String, dynamic>),
      quizGroup: $enumDecodeNullable(_$QuizGroupEnumMap, json['quiz_group'],
              unknownValue: QuizGroup.other) ??
          QuizGroup.other,
      id: (json['id'] as num).toInt(),
      title: json['title'] as String,
      subTitle: json['subTitle'] as String,
      desc: json['desc'] as String,
    );

const _$QuizTypeEnumMap = {
  QuizType.image: 'image',
  QuizType.question: 'question',
  QuizType.pass: 'pass',
  QuizType.liar: 'liar',
  QuizType.fly: 'fly',
  QuizType.reaction: 'reaction',
  QuizType.senseTimer: 'sense_timer',
};

const _$QuizGroupEnumMap = {
  QuizGroup.guess: 'guess',
  QuizGroup.liar: 'liar',
  QuizGroup.continuation: 'continuation',
  QuizGroup.charades: 'charades',
  QuizGroup.speed: 'speed',
  QuizGroup.other: 'other',
};
