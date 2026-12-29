import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/page_controller_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/router/router_provider.dart';
import 'package:quiz_monster/data/data_sources/app_version_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/app_version_entity.dart';
import 'package:quiz_monster/data/entities/quiz_detail_entity.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_params.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/app_update/app_update_gate.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/timer_widget.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;

class _Updates implements AppVersionDataSource {
  AppVersionEntity? policy;

  @override
  Future<AppVersionEntity?> fetch(String platform) async => policy;
}

class _Source extends Fake implements QuizDataSource {
  final levels = <int?>[];

  @override
  Future<List<QuizDetailEntity>> fetchQuizDetails(
    PaginationParams params,
  ) async {
    levels.add(params.p_level);
    return [
      for (final i in [0, 1])
        QuizDetailEntity(
          id: '$i',
          level: 2,
          imgUrl: null,
          question: '${levels.length}판 질문 $i',
          answer: '답 $i',
        ),
    ];
  }
}

class _Home extends QuizViewModel {
  @override
  PaginationState build() => PaginationSuccess(
    items: [
      quiz(1),
      const QuizModel(
        id: 2,
        title: '상식 퀴즈',
        subTitle: '',
        desc: '',
        type: QuizType.question,
        group: QuizGroup.other,
      ),
    ],
  );
}

class _Start extends InterstitialAdViewModel {
  final decisions = <int>[];
  VoidCallback? pending;

  @override
  InterstitialStatus build() => InterstitialStatus.idle;
  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) {
    decisions.add(roundId);
    if (roundId == 1) {
      onContinue();
    } else {
      pending = onContinue;
    }
  }
}

void main() {
  late ProviderContainer app;
  late _Source data;
  late _Start ad;
  late FakeStatisticsSource starts;
  late List<Map<String, Object>> events;

  Future<void> mount(
    WidgetTester tester, {
    QuizType type = QuizType.question,
    int completed = 0,
    _Updates? updates,
    String path = '/quiz-detail/1',
  }) async {
    final fonts = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Medium.ttf'));
    await fonts.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'review.completedRounds': completed,
    });
    data = _Source();
    ad = _Start();
    starts = FakeStatisticsSource();
    events = [];
    app = ProviderContainer(
      overrides: [
        if (updates != null)
          appVersionDataSourceProvider.overrideWithValue(updates),
        quizDataSourceProvider.overrideWithValue(data),
        quizStatisticsDataSourceProvider.overrideWithValue(starts),
        quizViewModelProvider.overrideWith(_Home.new),
        interstitialAdViewModelProvider.overrideWith(() => ad),
        countdownBeepProvider.overrideWithValue((
          play: (_) {},
          stop: () {},
        )),
        warningSoundProvider.overrideWithValue((
          play: (_) {},
          stop: () {},
        )),
        monetizationSettingsProvider.overrideWithValue(
          const AsyncData({MonetizationFeature.interstitial}),
        ),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async => events.add(event),
        )),
      ],
    );
    addTearDown(app.dispose);
    app.read(selectedQuizProvider.notifier).state = quiz(1, type);
    app.read(levelProvider.notifier).state = 2;
    app
        .read(quizRoundProvider.notifier)
        .start(
          duration: const Duration(seconds: 12),
          onContinue: () {},
        );
    final router = app.read(goRouterProvider);
    addTearDown(router.dispose);
    router.go(path);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: MaterialApp.router(
          routerConfig: router,
          builder: updates == null
              ? null
              : (_, child) => AppUpdateGate(child: child!),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    if (path != '/quiz-detail/1' || type != QuizType.question) return;
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 5));
    await tester.pump();
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    await tester.tap(find.text('마치기'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('표시한 문제 2개'), findsOneWidget);
    expect(find.textContaining('전면 광고'), findsNothing);
    expect(starts.ids, [1]);
    expect(ad.decisions, [1]);
  }

  Future<void> proceed(WidgetTester tester) async {
    ad.pending!();
    ad.pending!();
    await tester.pump();
    await tester.pump();
    expect(find.byType(TimeCountScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 5500));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final (action, expected) in [
    ('유지', 1),
    ('재시작', 0),
    ('선택 업데이트', 0),
  ]) {
    testWidgets('다섯 번째 결과에서 2초 후 리뷰 요청 여부를 확인한다 ($action)', (
      tester,
    ) async {
      PackageInfo.setMockInitialValues(
        appName: '퀴즈몬스터',
        packageName: 'test',
        version: '1.2.3',
        buildNumber: '123',
        buildSignature: '',
      );
      const channel = MethodChannel('dev.britannio.in_app_review');
      final messenger = tester.binding.defaultBinaryMessenger;
      var requests = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'requestReview') requests++;
        return call.method == 'isAvailable' ? true : null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(channel, null),
      );
      tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      final updates = action == '선택 업데이트' ? _Updates() : null;
      await mount(tester, completed: 4, updates: updates);
      expect(
        (await SharedPreferences.getInstance()).getInt(
          'review.completedRounds',
        ),
        5,
      );
      expect(requests, 0);
      if (action == '재시작') await tester.tap(find.text('다시 한 판'));
      if (updates != null) {
        updates.policy = AppVersionEntity.fromJson({
          'min_version': '1.2.3',
          'latest_version': '1.2.4',
        });
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(find.text('나중에 할래'), findsOneWidget);
      }
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(requests, expected);
    });
  }

  testWidgets('파리 5문제를 연속으로 진행하고 다시하기에서만 설정을 유지해 새 판을 시작한다', (
    tester,
  ) async {
    await mount(tester, type: QuizType.fly);
    final oldRound = app.read(quizRoundProvider)!;
    final fly = find.byKey(const ValueKey('fly-0'));
    for (var number = 1; number <= 5; number++) {
      expect(
        find.bySemanticsLabel('전체 5문제 중 $number번째'),
        findsOneWidget,
      );
      expect(find.text('정답 확인'), findsOneWidget);
      expect(find.byType(TimeCountScreen), findsNothing);
      expect(
        tester
            .widget<TimerWidget>(find.byType(TimerWidget))
            .remainingSeconds,
        12,
      );
      await tester.pump(Duration(seconds: number == 2 ? 12 : 2));
      final stopped = tester.getCenter(fly);
      await tester.tap(find.text('정답 확인'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(tester.getCenter(fly), stopped);
      expect(
        tester
            .widget<TimerWidget>(find.byType(TimerWidget))
            .remainingSeconds,
        number == 2 ? 0 : 10,
      );
      expect(starts.ids, [1]);
      expect(ad.decisions, [1]);
      expect(app.read(quizRoundProvider)!.id, oldRound.id);
      expect(events.map((e) => e['event']), [
        'game_start_confirmed',
        'game_playable',
      ]);
      if (number < 5) {
        final previous = tester.element(fly);
        expect(find.text('다시하기'), findsNothing);
        await tester.tap(find.text('다음 문제'));
        await tester.tap(find.text('다음 문제'));
        await tester.pump();
        expect(tester.element(fly), isNot(same(previous)));
      }
    }
    final oldFly = tester.element(fly);
    final position = tester.getCenter(fly);
    expect(find.text('다음 문제'), findsNothing);
    await tester.tap(find.text('다시하기'));
    await tester.tap(find.text('다시하기'));
    await tester.pump(const Duration(seconds: 8));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('게임 계속하기'), findsNothing);
    expect(tester.element(fly), same(oldFly));
    expect(tester.getCenter(fly), position);
    expect(find.byType(TimeCountScreen), findsNothing);
    expect(starts.ids, [1, 1]);
    expect(ad.decisions, [1, 2]);
    final nextRound = app.read(quizRoundProvider)!;
    expect(nextRound.id, isNot(oldRound.id));
    expect(nextRound.level, oldRound.level);
    expect(nextRound.duration, oldRound.duration);
    await proceed(tester);
    expect(tester.element(fly), isNot(same(oldFly)));
    expect(
      tester
          .widget<TimerWidget>(find.byType(TimerWidget))
          .remainingSeconds,
      12,
    );
    expect(find.text('정답 확인'), findsOneWidget);
    expect(find.text('다시하기'), findsNothing);
    expect(find.bySemanticsLabel('전체 5문제 중 1번째'), findsOneWidget);
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_playable',
      'game_start_confirmed',
      'game_playable',
    ]);
    expect(data.levels, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });

  testWidgets('다시 한 판은 이전 설정만 복원하고 광고 종료 후 같은 퀴즈를 한 번 새로 조회한다', (
    tester,
  ) async {
    await mount(tester);
    app.read(levelProvider.notifier).state = 1;
    await tester.tap(find.text('다시 한 판'));
    await tester.tap(find.text('다시 한 판'));
    await tester.pump(const Duration(seconds: 8));
    await tester.tap(find.byTooltip('결과 닫기'));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('퀴즈 결과를 닫고 홈으로 이동할까요?'), findsNothing);
    expect(ad.decisions, [1, 2]);
    expect(starts.ids, [1, 1]);
    expect(data.levels, [2]);
    expect(events.last['event'], 'game_start_confirmed');
    expect(events.last['entry'], 'replay');
    expect(find.byType(TimeCountScreen), findsNothing);
    await proceed(tester);
    expect(data.levels, [2, 2]);
    expect(app.read(currentIndexProvider), 0);
    expect(app.read(pageControllerProvider).page, 0);
    expect(app.read(showAnswerProvider), isFalse);
    expect(find.text('2판 질문 0'), findsOneWidget);
    expect(
      tester
          .widget<TimerWidget>(find.byType(TimerWidget))
          .remainingSeconds,
      12,
    );
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_playable',
      'last_question_viewed',
      'game_completed',
      'result_viewed',
      'game_start_confirmed',
      'game_playable',
      'replay_started',
    ]);
    expect(events[2]['question_number'], 2);
    expect(events.last['source_round_id'], 1);
    expect(events.last['round_id'], 2);
    await tester.tap(find.byTooltip('게임 종료'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('종료하기'));
    await tester.pumpAndSettle();
    expect(events.last['event'], 'game_exit');
    expect(events.last['round_id'], 2);
  });

  testWidgets('홈에서 다른 퀴즈를 시작해도 첫 플레이만 직전 결과와 연결한다', (tester) async {
    await mount(tester);
    expect(find.text('다른 퀴즈 고르기'), findsNothing);
    await tester.tap(find.text('홈으로'));
    await tester.pumpAndSettle();
    expect(find.byType(QuizScreen), findsOneWidget);
    expect(find.byType(StartQuizDialog), findsNothing);
    await tester.ensureVisible(find.text('기타 게임'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기타 게임'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('상식 퀴즈'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('상식 퀴즈'));
    await tester.pumpAndSettle();
    expect(find.byType(StartQuizDialog), findsOneWidget);
    expect(starts.ids, [1]);
    expect(ad.decisions, [1]);
    await tester.tap(find.text('게임 설정하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작하기'));
    await tester.pump();
    expect(ad.decisions, [1, 2]);
    expect(starts.ids, [1, 2]);
    expect(events.last['entry'], 'home');
    await proceed(tester);
    expect(events.last['event'], 'game_playable');
    expect(events.last['source_round_id'], 1);
    final rounds = app.read(quizRoundProvider.notifier);
    rounds.prepare(GameEntry.home);
    app.read(selectedQuizProvider.notifier).state = quiz(
      3,
      QuizType.fly,
    );
    rounds.start(
      duration: const Duration(seconds: 5),
      onContinue: () {},
    );
    ad.pending!();
    rounds.playable(3);
    expect(events.last.containsKey('source_round_id'), isFalse);
    expect(rounds.complete(3), isFalse);
    expect(
      events.where((e) => e['event'] == 'game_completed'),
      hasLength(1),
    );
    expect(
      events.where((e) => e['event'] == 'replay_started'),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('결과에서 뒤로가기를 취소해도 결과를 중복 기록하지 않는다', (tester) async {
    await mount(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('표시한 문제 2개'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '홈으로'));
    await tester.pumpAndSettle();
    expect(find.byType(QuizScreen), findsOneWidget);
    expect(
      events.where((e) => e['event'] == 'result_viewed'),
      hasLength(1),
    );
    expect(events.where((e) => e['event'] == 'game_exit'), isEmpty);
    expect(starts.ids, [1]);
    expect(ad.decisions, [1]);
  });

  testWidgets('완료한 판의 오래된 주소와 유실된 설정으로는 다시 시작하지 않는다', (tester) async {
    await mount(tester);
    final router = app.read(goRouterProvider);
    for (final extra in [99, '1']) {
      router.go('/result', extra: extra);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('퀴즈 결과를 확인할 수 없습니다'),
        findsOneWidget,
      );
      expect(find.text('다시 한 판'), findsNothing);
    }
    router.go('/time-count');
    await tester.pumpAndSettle();
    expect(find.text('퀴즈를 다시 선택해 주세요.'), findsOneWidget);
    final rounds = app.read(quizRoundProvider.notifier);
    rounds.prepare(GameEntry.home);
    rounds.start(onContinue: () => fail('설정이 없는 판을 시작함'));
    expect(app.read(quizRoundProvider), isNull);
    expect(starts.ids, [1]);
    expect(ad.decisions, [1]);
    expect(data.levels, [2]);
  });

  testWidgets('닫기 취소는 결과를 유지하고 설정이 사라진 경우 안내 후 홈으로 돌아간다', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.byTooltip('결과 닫기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('보통'), findsOneWidget);
    expect(find.text('12초'), findsOneWidget);

    app.read(selectedQuizProvider.notifier).state = null;
    await tester.tap(find.text('다시 한 판'));
    await tester.pumpAndSettle();
    expect(find.text('설정을 불러올 수 없습니다'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '홈으로'));
    await tester.pumpAndSettle();
    expect(find.byType(QuizScreen), findsOneWidget);
    expect(
      events.where((e) => e['event'] == 'result_viewed'),
      hasLength(1),
    );
    expect(starts.ids, [1]);
    expect(ad.decisions, [1]);
  });

  for (final path in ['/result', '/quiz-detail/2']) {
    testWidgets('설정과 일치하지 않는 $path 진입은 안내 후 홈으로 복구한다', (
      tester,
    ) async {
      await mount(tester, path: path);
      expect(find.textContaining('확인할 수 없습니다'), findsOneWidget);
      expect(find.text('다시 한 판'), findsNothing);
      await tester.tap(find.text(path == '/result' ? '홈으로' : '목록으로'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsOneWidget);
      expect(starts.ids, [1]);
      expect(ad.decisions, [1]);
      expect(data.levels, isEmpty);
    });
  }
}
