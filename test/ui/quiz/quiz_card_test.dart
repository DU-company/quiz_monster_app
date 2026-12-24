import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('공통 기본·미니게임·난이도 SVG를 번들에 포함하고 퀴즈별 에셋은 제외한다', () async {
    final paths = {
      'assets/icons/quiz-default.svg',
      for (final key in ['dice', 'yut', 'wheel', 'balls'])
        'assets/icons/mini/$key.svg',
      for (final key in ['random', 'easy', 'normal', 'hard'])
        'assets/icons/level/$key.svg',
    };
    final manifest = await AssetManifest.loadFromAssetBundle(
      rootBundle,
    );
    expect(manifest.listAssets(), containsAll(paths));
    expect(
      manifest.listAssets().where(
        (key) => key.startsWith('assets/icons/quiz/'),
      ),
      isEmpty,
    );
    for (final path in paths) {
      final info = await vg.loadPicture(SvgAssetLoader(path), null);
      expect(info.size.isEmpty, isFalse, reason: path);
      expect(info.size.width, info.size.height, reason: path);
      info.picture.dispose();
    }
  });

  testWidgets('상식 퀴즈에 공통 말풍선 아이콘을 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: QuizCard.fromModel(
              model: const QuizModel(
                id: 102,
                title: '상식 퀴즈',
                subTitle: '',
                desc: '',
                type: QuizType.question,
                group: QuizGroup.other,
              ),
              grid: true,
              isLiked: false,
              onLikePressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final icon = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(
      icon.bytesLoader,
      const SvgAssetLoader('assets/icons/quiz-default.svg'),
    );
    expect(icon.excludeFromSemantics, isTrue);
    expect(
      tester.getSize(find.byType(SvgPicture)),
      const Size.square(36),
    );
  });

  testWidgets('좁은 카드에서 제목과 설명이 늘어나고 찜 터치가 카드로 전달되지 않는다', (
    tester,
  ) async {
    var starts = 0;
    var likes = 0;
    const quiz = QuizModel(
      id: 12,
      title: '이어말하기 [드라마 제목]',
      subTitle: '문제를 보고 맞혀 보세요',
      desc: '',
      type: QuizType.question,
      group: QuizGroup.continuation,
    );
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
    expect(
      tester.getSize(find.byType(SvgPicture)),
      const Size.square(32),
    );
    expect(
      tester.getSize(find.byType(QuizCard)).height,
      greaterThan(96),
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
