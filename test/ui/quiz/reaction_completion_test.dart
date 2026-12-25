import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/reaction_average_box.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;

class _SkipAd extends InterstitialAdViewModel {
  @override
  InterstitialStatus build() => InterstitialStatus.idle;

  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) => onContinue();
}

void main() {
  for (final finish in [false, true]) {
    testWidgets('반응속도 유효 측정 ${finish ? 5 : 4}회 후 종료를 구분한다', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final events = <Object?>[];
      final container = ProviderContainer(
        overrides: [
          quizStatisticsDataSourceProvider.overrideWithValue(
            FakeStatisticsSource(),
          ),
          interstitialAdViewModelProvider.overrideWith(_SkipAd.new),
          measurementSessionProvider.overrideWithValue((
            sessionId: 1,
            platform: TargetPlatform.android,
            appVersion: '1',
            experimentGroup: 0,
            write: (event) async => events.add(event['event']),
          )),
        ],
      );
      addTearDown(container.dispose);
      container.read(selectedQuizProvider.notifier).state = quiz(
        100,
        QuizType.reaction,
      );
      container
          .read(quizRoundProvider.notifier)
          .start(onContinue: () {});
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
            builder: (_, _) =>
                const Scaffold(body: ReactionRateScreen()),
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
        expect(find.byType(ReactionAverageBox), findsNothing);
      }
      expect(events, ['game_start_confirmed', 'game_playable']);
      if (finish) {
        await tester.pump(const Duration(seconds: 5));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(pad);
        expect(events, isNot(contains('game_completed')));
        await tester.pumpAndSettle();
        expect(find.byType(ReactionAverageBox), findsOneWidget);
        expect(find.text('최고 기록'), findsOneWidget);
        expect(find.text('100 ms'), findsOneWidget);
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
      }
      await tester.tap(
        finish ? find.byTooltip('결과 닫기') : find.byTooltip('뒤로 가기'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.tapAt(const Offset(8, 8));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('게임 계속하기'), findsOneWidget);
      await tester.tap(find.text('종료하기'));
      await tester.pumpAndSettle();
      expect(find.text('테스트 홈'), findsOneWidget);
      expect(events, [
        'game_start_confirmed',
        'game_playable',
        if (finish) ...[
          'game_completed',
          'result_viewed',
        ] else
          'game_exit',
      ]);
    });
  }
}
