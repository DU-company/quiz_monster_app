import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_card.dart';

QuizModel _quiz(
  int id, {
  String title = '바뀐 제목',
  QuizType? type = QuizType.question,
  QuizGroup group = QuizGroup.other,
}) => QuizModel(
  id: id,
  title: title,
  subTitle: '문제를 보고 맞혀 보세요',
  desc: '',
  type: type,
  group: group,
);

class _MissingAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      throw FlutterError('누락된 파일');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('번들에 포함된 주제 20개, 바로가기 4개, 난이도 4개를 모두 디코딩한다', () async {
    final paths = {
      ...QuizTopic.values.map((t) => t.asset).whereType<String>(),
      for (final key in ['dice', 'yut', 'wheel', 'balls'])
        'assets/icons/mini/$key.svg',
      for (final key in ['all', 'easy', 'normal', 'hard'])
        'assets/icons/level/$key.svg',
    };
    expect(paths, hasLength(28));
    final manifest = await AssetManifest.loadFromAssetBundle(
      rootBundle,
    );
    expect(manifest.listAssets(), containsAll(paths));
    for (final path in paths) {
      final info = await vg.loadPicture(SvgAssetLoader(path), null);
      expect(info.size.isEmpty, isFalse, reason: path);
      expect(info.size.width, info.size.height, reason: path);
      info.picture.dispose();
    }
  });

  test('인물의 검은 실루엣 안에 흰 물음표가 있고 드라마 TV 화면은 비어 있다', () async {
    Future<ByteData> pixels(QuizTopic topic) async {
      final info = await vg.loadPicture(
        SvgAssetLoader(topic.asset!),
        null,
      );
      final image = await info.picture.toImage(48, 48);
      final data = await image.toByteData();
      image.dispose();
      info.picture.dispose();
      return data!;
    }

    final person = await pixels(QuizTopic.person);
    int rgba(ByteData data, int x, int y) =>
        data.getUint32((48 * y + x) * 4);
    expect(rgba(person, 14, 18), 0x161616ff);
    expect(rgba(person, 23, 10), 0xffffffff);
    expect(rgba(person, 24, 28), 0xffffffff);
    final drama = await pixels(QuizTopic.drama);
    expect(rgba(drama, 5, 21), 0x161616ff);
    for (var y = 17; y < 34; y++) {
      for (var x = 9; x < 32; x++) {
        expect(rgba(drama, x, y), 0xffffffff);
      }
    }
  });

  test('서버 제목과 무관하게 같은 주제의 ID는 모드 간 그림을 공유한다', () {
    final topics = {
      QuizTopic.flag: [1],
      QuizTopic.capital: [2],
      QuizTopic.person: [3, 23, 44],
      QuizTopic.mix: [10, 29, 40, 59],
      QuizTopic.word: [11, 21],
      QuizTopic.drama: [12],
      QuizTopic.movie: [13, 32, 46],
      QuizTopic.quote: [14, 70],
      QuizTopic.letter: [15, 61],
      QuizTopic.music: [16, 17],
      QuizTopic.animal: [22, 31, 45],
      QuizTopic.fruit: [41],
      QuizTopic.vegetable: [42],
      QuizTopic.food: [43],
      QuizTopic.fly: [80],
      QuizTopic.reaction: [100],
      QuizTopic.logo: [101],
      QuizTopic.knowledge: [102],
    };
    for (final entry in topics.entries) {
      for (final id in entry.value) {
        expect(
          QuizTopic.forQuiz(_quiz(id)),
          entry.key,
          reason: 'ID $id',
        );
      }
    }
  });

  test('미등록 ID는 제목이 같아도 유형·분류 또는 기본 그림을 사용한다', () {
    expect(
      QuizTopic.forQuiz(_quiz(999, type: QuizType.fly)),
      QuizTopic.fly,
    );
    expect(
      QuizTopic.forQuiz(_quiz(999, group: QuizGroup.liar)),
      QuizTopic.liar,
    );
    expect(
      QuizTopic.forQuiz(_quiz(999, group: QuizGroup.continuation)),
      QuizTopic.word,
    );
    expect(
      QuizTopic.forQuiz(_quiz(999, type: QuizType.image)),
      QuizTopic.image,
    );
    expect(
      QuizTopic.forQuiz(_quiz(999, title: '인물 맞추기', type: null)),
      QuizTopic.quiz,
    );
  });

  testWidgets('누락된 SVG는 같은 크기의 기본 아이콘으로 대체한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DefaultAssetBundle(
            bundle: _MissingAssetBundle(),
            child: Center(child: QuizTopicIcon(model: _quiz(3))),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byIcon(Icons.quiz_rounded)),
      const Size.square(40),
    );
  });

  testWidgets('좁은 카드에서 제목과 설명이 늘어나고 찜 터치가 카드로 전달되지 않는다', (
    tester,
  ) async {
    var starts = 0;
    var likes = 0;
    final quiz = _quiz(12, title: '이어말하기 [드라마 제목]');
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                textScaler: TextScaler.linear(1.6),
              ),
              child: SizedBox(
                width: 304,
                child: GestureDetector(
                  onTap: () => starts++,
                  child: QuizCard.fromModel(
                    model: quiz,
                    isLiked: true,
                    onLikePressed: () => likes++,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final drama = await tester.runAsync(
      () => rootBundle.loadString('assets/icons/quiz/drama.svg'),
    );
    await tester.pumpAndSettle();
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.bytesLoader, SvgStringLoader(drama!));
    expect(
      tester.getSize(find.byType(QuizCard)).height,
      greaterThan(81),
    );
    expect(find.text(quiz.subTitle), findsOneWidget);
    expect(find.byTooltip('찜 해제'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.heart_fill));
    expect(likes, 1);
    expect(starts, 0);
    await tester.tap(find.text(quiz.title));
    expect(starts, 1);
  });
}
