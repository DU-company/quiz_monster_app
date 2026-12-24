import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_card.dart';

import '../../data/quiz_statistics_test.dart' show quiz;

import 'controlled_quiz_image.dart';

void main() {
  late ui.Image image;
  late ControlledQuizImage source;
  late ProviderContainer container;
  late List<bool> results;
  const loading = '이미지를 불러오는 중이에요';
  const failure = '마지막 문제의 이미지를 불러오지 못했어요.';

  setUpAll(() async {
    image = await createTestImage();
  });
  tearDownAll(() => image.dispose());

  setUp(() {
    source = ControlledQuizImage();
    results = [];
    container = ProviderContainer(
      overrides: [quizImageProvider.overrideWithValue((_) => source)],
    );
  });
  tearDown(() => container.dispose());

  Future<void> display(
    WidgetTester tester, {
    int? attempt = 1,
    int index = 0,
    String? message,
  }) => tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: QuizDetailCard(
            detail: ImageQuizDetailModel(
              quiz: quiz(1, QuizType.image),
              id: 'item-$index',
              level: 2,
              answer: '숨긴 답',
              imgUrl: 'same-url',
            ),
            index: index,
            imageAttempt: attempt,
            imageFailureMessage: message,
            onImageResult: attempt == null
                ? null
                : (value) {
                    expect(
                      SchedulerBinding.instance.schedulerPhase,
                      SchedulerPhase.postFrameCallbacks,
                    );
                    results.add(value);
                  },
          ),
        ),
      ),
    ),
  );

  testWidgets('디코딩한 첫 프레임이 그려진 뒤에만 한 번 알리고 후속 프레임에도 이미지를 유지한다', (
    tester,
  ) async {
    await display(tester);
    expect(find.text(loading), findsOneWidget);
    source.frames.emit(image);
    expect(results, isEmpty);
    await tester.pump();
    expect(results, [true]);
    expect(find.text(loading), findsNothing);
    source.frames.emit(image);
    await display(tester);
    await display(tester, attempt: null);
    expect(
      tester.widget<RawImage>(find.byType(RawImage)).image,
      isNotNull,
    );
    expect(results, [true]);
  });

  testWidgets('미리 그린 이웃은 활성화한 뒤 보고하며 같은 URL의 다른 문항과 복습은 구분한다', (
    tester,
  ) async {
    await display(tester, attempt: null);
    source.frames.emit(image);
    await tester.pump();
    expect(results, isEmpty);
    await display(tester);
    expect(results, [true]);
    await display(tester, index: 1, attempt: 2);
    await display(tester, index: 0, attempt: 3);
    expect(results, [true, true, true]);
  });

  testWidgets('오류를 한 번만 보고하고 실패 안내에서 로딩과 정답을 숨긴다', (tester) async {
    await display(tester);
    source.frames.fail();
    await tester.pump();
    await display(tester);
    expect(results, [false]);
    await display(tester, attempt: null, message: failure);
    expect(find.text(failure), findsOneWidget);
    expect(find.text(loading), findsNothing);
    expect(find.textContaining('숨긴 답'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('타임아웃 안내로 교체한 뒤 늦게 온 프레임은 무시한다', (tester) async {
    await display(tester);
    await display(tester, attempt: null, message: failure);
    source.frames.emit(image);
    await tester.pump();
    expect(results, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(find.text(failure), findsOneWidget);
  });
}
