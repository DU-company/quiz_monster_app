import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/page_controller_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/detail_timer_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_state.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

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
  test('빈 패스 목록은 소진이 아니며 정답과 패스 모두 진행한 문항으로 센다', () {
    expect(PassState(itemCount: 0).exhausted, isFalse);
    final first = PassState(itemCount: 2, correctWords: ['첫째']);
    expect(first.exhausted, isFalse);
    expect(first.copyWith(passedWords: ['둘째']).exhausted, isTrue);
  });

  late ProviderContainer app;
  late int id;
  late FakeStatisticsSource starts;
  late List<Object?> events;
  late QuizRoundController rounds;
  const duration = Duration(seconds: 3);

  Future<void> mount(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    starts = FakeStatisticsSource();
    events = [];
    app = ProviderContainer(
      overrides: [
        quizStatisticsDataSourceProvider.overrideWithValue(starts),
        interstitialAdViewModelProvider.overrideWith(_SkipAd.new),
        warningSoundProvider.overrideWithValue((
          play: (_) {},
          stop: () {},
        )),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async => events.add(event['event']),
        )),
      ],
    );
    addTearDown(app.dispose);
    final model = quiz(5, QuizType.pass);
    app.read(selectedQuizProvider.notifier).state = model;
    app.read(passViewModelProvider.notifier).onPassChanged(1);
    final setting = app.listen(timeViewModelProvider, (_, _) {});
    app.read(timeViewModelProvider.notifier)
      ..onTimeChanged(duration)
      ..onTapStart(() {});
    id = app.read(quizRoundProvider)!.id;
    rounds = app.read(quizRoundProvider.notifier);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => DefaultLayout(
            child: QuizDetailSuccessView(
              quiz: model,
              items: [
                for (final word in ['기린', '얼룩말'])
                  PassQuizDetailModel(
                    quiz: model,
                    id: word,
                    level: 1,
                    answer: word,
                  ),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '/result',
          name: ResultScreen.routeName,
          builder: (_, state) =>
              ResultScreen(roundId: state.extra as int?),
        ),
        GoRoute(
          path: '/countdown',
          name: TimeCountScreen.routeName,
          builder: (_, _) => const Scaffold(body: Text('새 판 준비')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    setting.close();
    await tester.pump();
    rounds.playable(id);
  }

  testWidgets('마지막 입력 즉시 완료하고 만료와 연타가 겹쳐도 결과와 새 판은 한 번만 기록한다', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.text('PASS : 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(rounds.resultFor(id), isNull);
    await tester.pump(const Duration(milliseconds: 2699));
    await tester.tap(find.text('NEXT ▶'));
    final result = rounds.resultFor(id)!;
    expect(result.count, 2);
    expect(result.passedWords, ['기린']);
    expect(result.correctWords, ['얼룩말']);
    final timer = detailTimerViewModelProvider((
      roundId: id,
      waitForImage: false,
    ));
    expect(app.read(timer.notifier).isRunning, isFalse);
    await tester.tap(find.text('NEXT ▶'));
    app.read(passViewModelProvider.notifier).finish();
    await tester.pump(const Duration(milliseconds: 1));
    expect(events.where((e) => e == 'game_completed'), hasLength(1));
    expect(events, isNot(contains('result_viewed')));
    await tester.tap(find.text('결과 보기'));
    await tester.tap(find.text('결과 보기'));
    await tester.pumpAndSettle();
    expect(events.where((e) => e == 'result_viewed'), hasLength(1));
    expect(starts.ids, [5]);
    expect(find.textContaining('기린'), findsOneWidget);
    expect(find.textContaining('얼룩말'), findsOneWidget);
    await tester.tap(find.text('한 판 더'));
    await tester.tap(find.text('한 판 더'));
    await tester.pumpAndSettle();
    expect(find.text('새 판 준비'), findsOneWidget);
    expect(starts.ids, [5, 5]);
    final next = app.read(quizRoundProvider)!;
    expect(next.id, isNot(id));
    expect(next.duration, duration);
    expect(next.passes, 1);
    expect(app.read(currentIndexProvider), 0);
    final pass = app.read(passViewModelProvider);
    expect(pass.passCount, 1);
    expect(pass.correctWords, isEmpty);
    expect(pass.passedWords, isEmpty);
    expect(pass.finished || pass.didDrink || pass.advancing, isFalse);
    expect(rounds.resultFor(id), isNull);
    expect(events, isNot(contains('game_exit')));
    expect(events, isNot(contains('replay_started')));
  });

  testWidgets('페이지 이동 중 만료되면 이후 입력과 늦은 이동은 확정 내역을 바꾸지 않는다', (
    tester,
  ) async {
    await mount(tester);
    await tester.pump(const Duration(milliseconds: 2900));
    final pages = app.read(pageControllerProvider);
    await tester.tap(find.text('NEXT ▶'));
    await tester.pump();
    expect(app.read(passViewModelProvider).advancing, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    final pass = app.read(passViewModelProvider);
    expect(pass.timedOut, isTrue);
    expect(pass.advancing, isFalse);
    final vm = app.read(passViewModelProvider.notifier);
    vm.addPassByDrinking();
    await vm.onTapPass(pages, '늦은 입력');
    vm.finish();
    await tester.pump(const Duration(seconds: 1));
    expect(app.read(passViewModelProvider), same(pass));
    expect(app.read(currentIndexProvider), 0);
    expect(rounds.resultFor(id)?.correctWords, ['기린']);
    expect(rounds.resultFor(id)?.passedWords, isEmpty);
    expect(find.text('결과 보기'), findsOneWidget);
    expect(events.where((e) => e == 'game_completed'), hasLength(1));
    rounds.exit(id);
    expect(events, isNot(contains('game_exit')));
  });

  testWidgets('종료 확인 중에는 패스 총시간이 만료되지 않고 취소 후 남은 시간만 진행한다', (
    tester,
  ) async {
    await mount(tester);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byIcon(Icons.arrow_back_ios));
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect(rounds.resultFor(id), isNull);
    expect(events, isNot(contains('game_completed')));
    await tester.tap(find.text('게임 계속하기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2299));
    expect(rounds.resultFor(id), isNull);
    await tester.pump(const Duration(milliseconds: 1));
    expect(rounds.resultFor(id), isNotNull);
    expect(events.where((e) => e == 'game_completed'), hasLength(1));
  });
}
