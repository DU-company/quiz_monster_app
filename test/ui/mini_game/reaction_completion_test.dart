import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/mini_game/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_view_model.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource;

void main() {
  late FakeStatisticsSource source;
  setUp(() => source = FakeStatisticsSource());
  for (final finish in [false, true]) {
    testWidgets('반응속도 유효 측정 ${finish ? 5 : 4}회 후 종료를 구분한다', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(
        overrides: [
          quizStatisticsDataSourceProvider.overrideWithValue(source),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/play',
        routes: [
          GoRoute(
            path: '/',
            name: QuizScreen.routeName,
            builder: (_, _) => const Scaffold(body: Text('테스트 홈')),
          ),
          GoRoute(
            path: '/play',
            builder: (_, _) => const ReactionRateScreen(),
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
      final pad = find.byKey(const Key('reaction-pad'));
      await tester.tap(pad);
      await tester.pump();
      expect(find.text('너무 빨리 눌렀어요'), findsOneWidget);
      await tester.tap(find.text('다시 시도'));
      await tester.pump();
      expect(
        container.read(reactionViewModelProvider).currentStep,
        1,
      );
      for (var i = 1; i <= 4; i++) {
        await tester.pump(const Duration(seconds: 5));
        await tester.pump(Duration(milliseconds: 100 * i));
        await tester.tap(pad);
        await tester.tap(pad);
        await tester.pump();
        expect(
          container.read(reactionViewModelProvider).resultList,
          hasLength(i),
        );
        await tester.tap(find.text('다음 회차'));
        await tester.pump();
        expect(
          find.byKey(const Key('measurement-result')),
          findsNothing,
        );
      }
      expect(source.miniGames.single.rpcKey, 'reaction');
      if (finish) {
        await tester.pump(const Duration(seconds: 5));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(pad);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('measurement-result')),
          findsOneWidget,
        );
        expect(find.text('최고 기록 100 ms'), findsOneWidget);
        expect(
          find.text('300 ms', findRichText: true),
          findsOneWidget,
        );
        for (final value in [100, 200, 300, 400, 500]) {
          expect(find.text('$value'), findsOneWidget);
        }
        expect(find.text('다시 한 판'), findsOneWidget);
        expect(find.text('다른 퀴즈 고르기'), findsNothing);
        expect(find.text('홈으로'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await tester.tap(find.text('다시 한 판'));
        await tester.tap(find.text('다시 한 판'));
        await tester.pump();
        expect(
          container.read(reactionViewModelProvider).resultList,
          isEmpty,
        );
        expect(source.miniGames.map((key) => key.rpcKey), [
          'reaction',
          'reaction',
        ]);
      }
      await tester.tap(find.byTooltip('뒤로 가기'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.tapAt(const Offset(8, 8));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('게임 계속하기'), findsOneWidget);
      await tester.tap(find.text('종료하기'));
      await tester.pumpAndSettle();
      expect(find.text('테스트 홈'), findsOneWidget);
      expect(source.ids, isEmpty);
    });
  }
}
