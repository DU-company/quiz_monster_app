import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/widgets/liar_body.dart';
import 'package:quiz_monster/ui/quiz/no_pass/no_pass_quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/pass/set_pass_screen.dart';

const _passQuiz = QuizModel(
  id: 21,
  title: '몸으로 말해요',
  subTitle: '',
  desc: '',
  type: QuizType.pass,
  group: QuizGroup.charades,
);

List<QuizDetailModel> _passItems(int count) => [
  for (var index = 0; index < count; index++)
    PassQuizDetailModel(
      quiz: _passQuiz,
      id: '$index',
      level: 1,
      answer: '단어 $index',
    ),
];

Widget _screen(ProviderContainer container, Widget child) =>
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(body: Column(children: [child])),
      ),
    );

void main() {
  for (final count in [0, 1, 9]) {
    testWidgets('패스 $count회 설정과 게임 진행 중 광고를 요청하지 않는다', (
      tester,
    ) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      const channel = 'plugins.flutter.io/google_mobile_ads';
      var adCalls = 0;
      messenger.setMockMessageHandler(channel, (message) async {
        adCalls++;
        return null;
      });
      addTearDown(
        () => messenger.setMockMessageHandler(channel, null),
      );

      await tester.binding.setSurfaceSize(const Size(412, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(selectedQuizProvider.notifier).state = _passQuiz;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const SetPassScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('광고'), findsNothing);
      expect(container.read(passViewModelProvider).passCount, 3);
      await tester.tap(find.text(count == 9 ? '5회' : '0회'));
      await tester.pump();
      if (count == 1) {
        await tester.tap(find.byTooltip('패스 횟수 늘리기'));
        await tester.pump();
      }
      if (count == 9) {
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.byTooltip('패스 횟수 늘리기'));
          await tester.pump();
        }
      }
      expect(container.read(passViewModelProvider).passCount, count);
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
      expect(find.text('전체 시간'), findsOneWidget);
      expect(router.canPop(), isFalse);
      expect(container.read(passViewModelProvider).passCount, count);

      final controller = PageController();
      addTearDown(controller.dispose);
      Widget game(int seconds) => _screen(
        container,
        PassQuizScreen(
          items: _passItems(3),
          pageController: controller,
          remainingSeconds: seconds,
        ),
      );
      await tester.pumpWidget(game(60));
      await tester.pumpAndSettle();
      expect(find.textContaining('광고'), findsNothing);
      if (count == 0) {
        await tester.tap(find.text('PASS : 0'));
        await tester.pumpAndSettle();
        expect(container.read(currentIndexProvider), 0);
      }

      final addPass = find.textContaining('한 잔 마시고');
      await tester.tap(addPass);
      await tester.tap(addPass);
      await tester.pump();
      expect(addPass, findsNothing);
      expect(
        container.read(passViewModelProvider).passCount,
        count + 1,
      );
      await tester.tap(find.text('PASS : ${count + 1}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('NEXT ▶'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(game(0));
      await tester.pumpAndSettle();
      final state = container.read(passViewModelProvider);
      expect(state.passCount, count);
      expect(state.passedWords, ['단어 0']);
      expect(state.correctWords, ['단어 1']);
      expect(find.text('결과 보기'), findsOneWidget);
      expect(find.text('NEXT ▶'), findsNothing);
      expect(adCalls, 0);
    });
  }

  testWidgets('NEXT/PASS 연타와 이동 중 재입력에도 문항마다 한 번만 집계한다', (
    tester,
  ) async {
    final container = ProviderContainer();
    final controller = PageController();
    addTearDown(container.dispose);
    addTearDown(controller.dispose);
    final items = [
      for (var index = 0; index < 30; index++)
        PassQuizDetailModel(
          quiz: _passQuiz,
          id: '$index',
          level: 1,
          answer: '같은 단어',
        ),
    ];
    await tester.pumpWidget(
      _screen(
        container,
        PassQuizScreen(
          items: items,
          pageController: controller,
          remainingSeconds: 60,
        ),
      ),
    );
    await tester.pump();
    final notifier = container.read(passViewModelProvider.notifier);
    for (var index = 0; index < 30; index++) {
      for (var tap = 0; tap < 50; tap++) {
        notifier.onTapCorrect(controller, items[index].answer);
        notifier.onTapPass(controller, items[index].answer);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      // onPageChanged가 먼저 발생해도 이동 완료 전 입력은 받지 않는다.
      notifier.onTapCorrect(controller, '중복 입력');
      await tester.pumpAndSettle();
      final state = container.read(passViewModelProvider);
      expect(state.correctWords.length, index + 1);
      expect(state.passedWords, isEmpty);
      expect(state.passCount, 3);
      expect(container.read(currentIndexProvider), index + 1);
    }
    notifier.onTapCorrect(controller, '마지막 문항 재입력');
    expect(
      container.read(passViewModelProvider).correctWords.length,
      30,
    );
    expect(find.text('💣 GAME OVER 💣'), findsOneWidget);

    notifier.reset();
    controller.jumpToPage(0);
    await tester.pumpAndSettle();
    await tester.tap(find.text('NEXT ▶'));
    await tester.pumpAndSettle();
    expect(
      container.read(passViewModelProvider).correctWords.length,
      1,
    );
  });

  testWidgets('PASS 연타도 패스 한 번과 문항 한 개만 소비한다', (tester) async {
    final container = ProviderContainer();
    final controller = PageController();
    addTearDown(container.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _screen(
        container,
        PassQuizScreen(
          items: _passItems(2),
          pageController: controller,
          remainingSeconds: 60,
        ),
      ),
    );
    await tester.pump();
    final notifier = container.read(passViewModelProvider.notifier);
    for (var tap = 0; tap < 50; tap++) {
      notifier.onTapPass(controller, '단어 0');
      notifier.onTapCorrect(controller, '단어 0');
    }
    await tester.pumpAndSettle();
    final state = container.read(passViewModelProvider);
    expect(state.passCount, 2);
    expect(state.passedWords, ['단어 0']);
    expect(state.correctWords, isEmpty);
    expect(container.read(currentIndexProvider), 1);
  });

  testWidgets('패스 화면은 받은 문항이 2개면 두 번째 뒤에서 종료한다', (tester) async {
    final container = ProviderContainer();
    final controller = PageController();
    addTearDown(container.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _screen(
        container,
        PassQuizScreen(
          items: _passItems(2),
          pageController: controller,
          remainingSeconds: 60,
        ),
      ),
    );
    await tester.pump();
    expect(container.read(passViewModelProvider).itemCount, 2);

    await tester.tap(find.text('NEXT ▶'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('NEXT ▶'));
    await tester.pumpAndSettle();

    expect(find.text('💣 GAME OVER 💣'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('패스 화면은 빈 문항과 범위 밖 인덱스를 안전하게 종료한다', (tester) async {
    final container = ProviderContainer();
    final controller = PageController();
    addTearDown(container.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _screen(
        container,
        PassQuizScreen(
          items: const [],
          pageController: controller,
          remainingSeconds: 60,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('💣 GAME OVER 💣'), findsOneWidget);

    container.read(currentIndexProvider.notifier).state = 31;
    await tester.pumpWidget(
      _screen(
        container,
        PassQuizScreen(
          items: _passItems(31),
          pageController: controller,
          remainingSeconds: 60,
        ),
      ),
    );
    await tester.pump();
    expect(container.read(passViewModelProvider).itemCount, 30);
    expect(find.text('💣 GAME OVER 💣'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('일반 퀴즈는 빈 문항과 범위 밖 인덱스를 안내한다', (tester) async {
    final container = ProviderContainer();
    final controller = PageController();
    addTearDown(container.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _screen(
        container,
        NoPassQuizScreen(
          items: const [],
          pageController: controller,
          remainingSeconds: 60,
          onNextPressed: () {},
          onPrevPressed: () {},
          showAnswerPressed: () {},
        ),
      ),
    );
    expect(find.text('표시할 문제가 없습니다.'), findsOneWidget);

    container.read(currentIndexProvider.notifier).state = 5;
    await tester.pump();
    expect(find.text('표시할 문제가 없습니다.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('라이어 화면은 빈 문항에서 첫 항목을 읽지 않는다', (tester) async {
    final container = ProviderContainer();
    final controller = PageController();
    addTearDown(container.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _screen(
        container,
        LiarBody(
          items: const [],
          pageController: controller,
          playerCount: 3,
          showAnswer: false,
          currentIndex: 0,
          liarIndices: {1},
          isLastPage: false,
          onTapButton: () {},
        ),
      ),
    );

    expect(find.text('표시할 문제가 없습니다.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
