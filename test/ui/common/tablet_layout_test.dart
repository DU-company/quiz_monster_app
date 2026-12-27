import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/responsive/device_orientation.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_details/question_quiz_detail_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/no_pass/no_pass_quiz_screen.dart';
import '../../data/quiz_statistics_test.dart' show quiz;

void main() {
  testWidgets('Android 회전 정책은 물리 화면 기준이고 배치는 앱 창 기준이다', (
    tester,
  ) async {
    final display = tester.view.display;
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);
    display.size = const Size(780, 1688);
    addTearDown(display.reset);
    addTearDown(tester.view.reset);
    final calls = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        calls.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      DeviceOrientationPolicy(
        child: MaterialApp(
          home: Builder(
            builder: (context) =>
                Text(context.isTabletLandscape ? '가로' : '세로'),
          ),
        ),
      ),
    );
    expect(calls, [
      ['DeviceOrientation.portraitUp'],
    ]);
    display.size = const Size(2266, 1488);
    await tester.pump();
    expect(calls.last, isEmpty);
    expect(find.text('세로'), findsOneWidget);
    tester.view.physicalSize = const Size(2266, 1488);
    await tester.pump();
    expect(find.text('가로'), findsOneWidget);
    tester.view.physicalSize = const Size(1488, 2266);
    await tester.pump();
    expect(find.text('세로'), findsOneWidget);
    expect(calls, hasLength(2));
    display.size = const Size(1688, 780);
    await tester.pump();
    expect(calls.last, ['DeviceOrientation.portraitUp']);
  });

  testWidgets('문항과 정답은 회전해도 유지하고 가로에서는 양쪽으로 이동 버튼만 옮긴다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(744, 1133);
    addTearDown(tester.view.reset);
    final container = ProviderContainer.test();
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                NoPassQuizScreen(
                  pageController: controller,
                  remainingSeconds: 4,
                  onNextPressed: () => controller.jumpToPage(1),
                  onPrevPressed: () => controller.jumpToPage(0),
                  showAnswerPressed: () =>
                      container
                              .read(showAnswerProvider.notifier)
                              .state =
                          true,
                  items: [
                    for (var i = 0; i < 3; i++)
                      QuestionQuizDetailModel(
                        quiz: quiz(2, QuizType.question),
                        id: 'item-$i',
                        level: 1,
                        answer: '태평양$i',
                        question: '바다$i',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final right = find.byIcon(Icons.chevron_right_rounded);
    final left = find.byIcon(Icons.chevron_left_rounded);
    await tester.tap(right);
    await tester.pumpAndSettle();
    expect(controller.page, 1);
    tester.view.physicalSize = const Size(1133, 744);
    await tester.pumpAndSettle();
    expect(controller.page, 1);
    final center = tester.getCenter(find.byType(PageView));
    expect(tester.getCenter(left).dy, closeTo(center.dy, 1));
    expect(tester.getCenter(right).dy, closeTo(center.dy, 1));
    final toggle = tester.getCenter(find.text('정답 보기'));
    await tester.tap(find.text('정답 보기'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byType(PageView)), center);
    final answer = find.text('태평양1');
    expect(answer, findsOneWidget);
    expect(find.text('정답'), findsNothing);
    final bounds = tester.getRect(answer);
    expect(
      bounds.top,
      greaterThan(tester.getRect(find.byType(PageView)).bottom),
    );
    expect(bounds.center.dx, closeTo(center.dx, 1));
    expect(bounds.bottom, lessThan(toggle.dy));
    expect(tester.getCenter(find.text('정답 숨기기')), toggle);
    expect(
      find.ancestor(
        of: answer,
        matching: find.byType(OutlinedButton),
      ),
      findsNothing,
    );
    tester.view.physicalSize = const Size(1024, 1366);
    await tester.pumpAndSettle();
    expect(controller.page, 1);
    expect(find.text('정답 숨기기'), findsOneWidget);
    expect(
      tester.getCenter(right).dy,
      greaterThan(tester.getRect(find.byType(PageView)).bottom),
    );
  });
}
