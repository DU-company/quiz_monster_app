import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';

Future<void> _open(
  WidgetTester tester,
  Map<String, dynamic> fields, {
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(
    tester.platformDispatcher.clearTextScaleFactorTestValue,
  );
  final quiz = QuizModel.fromEntity(
    QuizEntity.fromJson({
      'id': 555,
      'game_type': 'question',
      'quiz_group': 'other',
      'title': '새 퀴즈',
      'subTitle': '홈 부제',
      'desc': '기존 설명',
      ...fields,
    }),
  );
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  StartQuizDialog.show(context, quiz, GameEntry.home),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

Finder _bodyText(String text) => find.byWidgetPredicate(
  (widget) => widget is Text && widget.semanticsLabel == text,
);

void main() {
  testWidgets('소개와 예시를 작은 모달에 표시하고 바깥을 누르면 닫힌다', (tester) async {
    await _open(tester, {
      'description': '초성에 맞는 단어를\n먼저 외치기.',
      'example_question': 'ㄱㄴ',
      'example_answer': '고뇌, 강남, 그늘',
      'quiz_guide': {
        'play_mode': 'individual',
        'instructions': ['첫 단계', '다음 단계'],
      },
    });
    expect(find.text('개인전'), findsOneWidget);
    expect(_bodyText('초성에 맞는 단어를\n먼저 외치기.'), findsOneWidget);
    expect(_bodyText('기존 설명'), findsNothing);
    expect(find.text('ㄱㄴ'), findsOneWidget);
    expect(find.text('고뇌, 강남, 그늘'), findsOneWidget);
    expect(
      tester.getTopLeft(_bodyText('첫 단계')).dy,
      lessThan(tester.getTopLeft(_bodyText('다음 단계')).dy),
    );
    expect(find.textContaining('인 이상'), findsNothing);
    expect(find.textContaining('전면 광고'), findsNothing);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byType(StartQuizDialog), findsNothing);
  });

  testWidgets('가이드가 없으면 유형별 설명을 덧붙이지 않고 기존 설명만 표시한다', (tester) async {
    await _open(tester, {
      'game_type': 'liar',
    }, size: const Size(744, 1133));
    expect(_bodyText('기존 설명'), findsOneWidget);
    expect(find.text('1'), findsNothing);
    expect(find.text('개인전'), findsNothing);
    expect(
      tester.getSize(find.byType(SingleChildScrollView)).width,
      lessThan(405),
    );
    expect(
      tester.getSize(find.byType(SingleChildScrollView)).height,
      lessThan(300),
    );
  });

  testWidgets('작은 화면과 큰 글자에서 긴 안내만 스크롤하고 버튼 위치를 유지한다', (
    tester,
  ) async {
    const last = '마지막 단계까지 읽을 수 있어요.';
    await _open(
      tester,
      {
        'title': '라이어 게임 [인물&캐릭터]',
        'game_type': 'liar',
        'description': '제시어를 모르는 라이어를 찾아내세요.',
        'quiz_guide': {
          'play_mode': 'individual',
          'min_players': 3,
          'instructions': [
            '하나씩 돌아가며 몰래 제시어를 확인해요.',
            '제시어가 무엇인지 한 명씩 설명해요.',
            '모두의 설명을 듣고 라이어를 찾으세요.',
            last,
          ],
        },
      },
      size: const Size(320, 568),
      scale: 1.6,
    );
    expect(find.text('3인 이상'), findsOneWidget);
    final button = find.text('게임 설정하기').hitTestable();
    final close = find.byTooltip('닫기').hitTestable();
    final startY = tester.getCenter(button).dy;
    final closeY = tester.getCenter(close).dy;
    expect(_bodyText(last).hitTestable(), findsNothing);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1400),
    );
    await tester.pumpAndSettle();
    expect(_bodyText(last).hitTestable(), findsOneWidget);
    expect(tester.getCenter(button).dy, startY);
    expect(tester.getCenter(close).dy, closeY);
    expect(tester.takeException(), isNull);
  });
}
