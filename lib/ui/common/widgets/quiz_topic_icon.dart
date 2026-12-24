import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';

/// 03 RED의 주제 키. 전용 SVG가 없는 주제는 내장 아이콘을 쓴다.
enum QuizTopic {
  flag,
  capital,
  person,
  movie,
  drama,
  mix,
  fruit,
  vegetable,
  food,
  animal,
  quote,
  word,
  music,
  action,
  sport,
  job,
  liar,
  fly,
  reaction,
  letter,
  logo(Icons.token_rounded),
  knowledge(Icons.lightbulb_rounded),
  image(Icons.image_rounded),
  quiz(Icons.quiz_rounded);

  const QuizTopic([this.glyph]);

  final IconData? glyph;
  String? get asset =>
      glyph == null ? 'assets/icons/quiz/$name.svg' : null;

  // 같은 주제는 퀴즈 진행 방식이나 서버 제목에 관계없이 공유한다.
  static const _byId = <int, QuizTopic>{
    1: flag,
    2: capital,
    3: person,
    10: mix,
    11: word,
    12: drama,
    13: movie,
    14: quote,
    15: letter,
    16: music,
    17: music,
    21: word,
    22: animal,
    23: person, // 챔피언 캐릭터
    29: mix,
    31: animal,
    32: movie,
    40: mix,
    41: fruit,
    42: vegetable,
    43: food,
    44: person,
    45: animal,
    46: movie,
    59: mix,
    61: letter,
    70: quote,
    80: fly,
    100: reaction,
    101: logo,
    102: knowledge,
  };

  static QuizTopic forQuiz(QuizModel model) {
    final topic = _byId[model.id];
    if (topic != null) return topic;

    return switch (model.type) {
      QuizType.fly => fly,
      QuizType.reaction => reaction,
      QuizType.liar => liar,
      _ => switch (model.group) {
        QuizGroup.liar => liar,
        QuizGroup.continuation => word,
        QuizGroup.charades || QuizGroup.speed => mix,
        _ => model.type == QuizType.image ? image : quiz,
      },
    };
  }
}

/// 제목과 함께 배치하는 장식용 아이콘. 흰색 디테일을 위해 SVG 색을 유지한다.
class QuizTopicIcon extends ConsumerWidget {
  const QuizTopicIcon({super.key, required this.model, this.size});

  final QuizModel model;
  final double? size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final dimension = size ?? theme.layout.quizIconSize;
    final topic = QuizTopic.forQuiz(model);
    final path = topic.asset;

    Widget glyph(IconData? data) => Icon(
      data ?? Icons.quiz_rounded,
      size: dimension,
      color: theme.color.ink,
    );

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: dimension,
        child: path == null
            ? glyph(topic.glyph)
            : FutureBuilder<String>(
                key: ValueKey(path),
                // 번들이 캐시한 원본을 사용하고 파일 누락은 SVG 디코딩 전에 처리한다.
                future: DefaultAssetBundle.of(
                  context,
                ).loadString(path),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return glyph(null);
                  final svg = snapshot.data;
                  if (svg == null) return const SizedBox.shrink();
                  return SvgPicture.string(
                    svg,
                    errorBuilder: (_, _, _) => glyph(null),
                  );
                },
              ),
      ),
    );
  }
}
