import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_success_view.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/quiz_detail_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_state.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_view_model.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/level/set_level_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/pass/set_pass_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';
import 'package:quiz_monster/ui/wishlist/wishlist_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;

class _StartAd extends InterstitialAdViewModel {
  final starts = <int>[];
  final continuations = <VoidCallback>[];
  bool deferCompletion = false;

  @override
  InterstitialStatus build() => InterstitialStatus.idle;

  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) {
    starts.add(roundId);
    continuations.add(onContinue);
    if (!deferCompletion) onContinue();
  }
}

class _Detail extends QuizDetailViewModel {
  _Detail() : super(41);

  @override
  QuizDetailState build() => QuizDetailLoading();

  void respond(QuizDetailState value) => state = value;
}

void main() {
  late FakeStatisticsSource source;
  late _StartAd ad;
  late ProviderContainer container;
  final events = <Map<String, Object>>[];
  var proceeds = 0;
  void proceed() => proceeds++;
  setUp(() {
    proceeds = 0;
    events.clear();
    source = FakeStatisticsSource();
    ad = _StartAd();
    container = ProviderContainer(
      overrides: [
        quizStatisticsDataSourceProvider.overrideWithValue(source),
        quizDetailViewModelProvider(41).overrideWith(_Detail.new),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async => events.add(event),
        )),
        interstitialAdViewModelProvider.overrideWith(() => ad),
      ],
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('PonnamKarthik/fluttertoast'),
          (_) async => true,
        );
  });
  tearDown(() => container.dispose());

  for (final (id, type) in [
    (1, QuizType.image),
    (2, QuizType.question),
    (21, QuizType.pass),
    (80, QuizType.fly),
    (777, QuizType.senseTimer),
  ]) {
    testWidgets(
      'time quiz $id counts valid start once, skips invalid time',
      (tester) async {
        container.read(selectedQuizProvider.notifier).state = quiz(
          id,
          type,
        );
        final subscription = container.listen(
          timeViewModelProvider,
          (_, _) {},
        );
        addTearDown(subscription.close);
        final vm = container.read(timeViewModelProvider.notifier);
        vm.onTimeChanged(const Duration(seconds: 2));
        vm.onTapStart(proceed);
        expect(source.ids, isEmpty);
        if (type == QuizType.senseTimer) {
          vm.onTimeChanged(const Duration(seconds: 31));
          vm.onTapStart(proceed);
          expect(source.ids, isEmpty);
        }
        vm.onTimeChanged(const Duration(seconds: 3));
        vm.onTapStart(proceed);
        vm.onTapStart(proceed);
        await tester.pump();
        expect(source.ids, [id]);
        expect(ad.starts, [1]);
        expect(proceeds, 1);
        expect(events.single['event'], 'game_start_confirmed');
        expect(events.single['quiz_type'], type.name);
        expect(
          container.read(quizRoundProvider)?.duration,
          const Duration(seconds: 3),
        );
        vm.prepareStart();
        container
            .read(timeViewModelProvider.notifier)
            .onTapStart(proceed);
        await tester.pump();
        expect(source.ids, [id, id]);
      },
    );
  }

  testWidgets('실제 시작 경로에서 사전 로드가 실패해도 매 판 통계와 진행은 한 번이다', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final app = ProviderContainer(
      overrides: [
        quizStatisticsDataSourceProvider.overrideWithValue(source),
        interstitialAdLoaderProvider.overrideWithValue(
          () async => throw StateError('offline'),
        ),
      ],
    );
    addTearDown(app.dispose);
    app.read(selectedQuizProvider.notifier).state = quiz(
      80,
      QuizType.fly,
    );
    app.read(adCountProvider);
    app.listen(interstitialAdViewModelProvider, (_, _) {});
    app.listen(timeViewModelProvider, (_, _) {});
    await tester.pump(Duration.zero);
    expect(
      app.read(interstitialAdViewModelProvider),
      InterstitialStatus.failed,
    );
    final vm = app.read(timeViewModelProvider.notifier);
    for (var i = 0; i < 3; i++) {
      vm.prepareStart();
      vm.onTapStart(proceed);
      vm.onTapStart(proceed);
    }
    expect(proceeds, 3);
    expect(source.ids, [80, 80, 80]);
    expect(app.read(adCountProvider), 3);
    app.dispose();
    await tester.pump(Duration.zero);
  });

  for (final failure in [false, true]) {
    testWidgets(
      'statistics pending/error does not delay start (failure=$failure)',
      (tester) async {
        final subscription = container.listen(
          timeViewModelProvider,
          (_, _) {},
        );
        addTearDown(subscription.close);
        final pending = Completer<void>();
        source.response = () => failure
            ? Future.error(StateError('offline'))
            : pending.future;
        container.read(selectedQuizProvider.notifier).state = quiz(
          80,
          QuizType.fly,
        );
        container
            .read(timeViewModelProvider.notifier)
            .onTapStart(proceed);
        expect(ad.starts, [1]);
        expect(proceeds, 1);
        if (!failure) pending.complete();
        await tester.pump();
        expect(source.ids, [80]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('지연된 이전 판과 중복 닫힘은 현재 판을 다시 진행하지 않는다', (tester) async {
    ad.deferCompletion = true;
    container.read(selectedQuizProvider.notifier).state = quiz(
      21,
      QuizType.pass,
    );
    final rounds = container.read(quizRoundProvider.notifier);
    final vm = container.read(timeViewModelProvider.notifier);
    container.read(passViewModelProvider.notifier).onPassChanged(9);
    vm.onTapStart(proceed);
    expect(proceeds, 0);
    final first = container.read(quizRoundProvider)!;
    expect(first.passes, 9);
    rounds.prepare(GameEntry.wishlist);
    vm.prepareStart();
    vm.onTapStart(proceed);
    ad.continuations.first();
    expect(proceeds, 0);
    ad.continuations.last();
    ad.continuations.last();
    expect(proceeds, 1);
    rounds.playable(first.id);
    rounds.exit(first.id);
    final current = container.read(quizRoundProvider)!;
    expect(current.entry, GameEntry.wishlist);
    rounds.playable(current.id);
    rounds.playable(current.id);
    rounds.exit(current.id);
    rounds.exit(current.id);
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_start_confirmed',
      'game_playable',
      'game_exit',
    ]);
    expect(source.ids, [21, 21]);
    await tester.pump(Duration.zero);
  });

  testWidgets(
    'liar new settings attempt counts again and preserves player selection',
    (tester) async {
      container.read(selectedQuizProvider.notifier).state = quiz(
        41,
        QuizType.liar,
      );
      final vm = container.read(liarCountProvider.notifier);
      vm.setPlayers(4);
      vm.setCount(2);
      vm.onStart(proceed);
      vm.onStart(proceed);
      expect(source.ids, [41]);
      expect(container.read(quizRoundProvider)?.players, 4);
      expect(container.read(quizRoundProvider)?.liars, 2);
      vm.prepareStart();
      expect(container.read(liarCountProvider), 2);
      expect(container.read(playerViewModelProvider), 4);
      vm.onStart(proceed);
      await container.pump();
      expect(source.ids, [41, 41]);
      expect(ad.starts, [1, 2]);
    },
  );

  Future<void> mount(WidgetTester tester, Widget child) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(body: child),
        ),
        GoRoute(
          path: '/home',
          name: QuizScreen.routeName,
          builder: (_, _) => const Scaffold(body: Text('테스트 홈')),
        ),
        GoRoute(
          path: '/level',
          name: SetLevelScreen.routeName,
          builder: (_, _) => const SetLevelScreen(),
        ),
        GoRoute(
          path: '/pass',
          name: SetPassScreen.routeName,
          builder: (_, _) => const SetPassScreen(),
        ),
        GoRoute(
          path: '/players',
          name: PlayerScreen.routeName,
          builder: (_, _) => const PlayerScreen(),
        ),
        GoRoute(
          path: '/time',
          name: SetTimeScreen.routeName,
          builder: (_, _) => const SetTimeScreen(),
        ),
        GoRoute(
          path: '/countdown',
          name: TimeCountScreen.routeName,
          builder: (_, _) => const Scaffold(body: Text('countdown')),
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
    await tester.pump();
  }

  testWidgets('같은 판의 실패·빈 응답·재조회는 집계하지 않고 첫 표시와 확정 이탈만 기록한다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 900);
    addTearDown(tester.view.reset);
    final model = quiz(41, QuizType.liar);
    container.read(selectedQuizProvider.notifier).state = model;
    container.read(liarCountProvider.notifier).onStart(proceed);
    await mount(tester, const QuizDetailScreen(41));
    final detail =
        container.read(quizDetailViewModelProvider(41).notifier)
            as _Detail;
    detail.respond(QuizDetailError('조회 실패'));
    await tester.pump();
    detail.respond(QuizDetailSuccess(quiz: model, items: []));
    await tester.pump();
    expect(events.single['event'], 'game_start_confirmed');
    for (var i = 0; i < 2; i++) {
      detail.respond(
        QuizDetailSuccess(
          quiz: model,
          items: [
            LiarQuizDetailModel(
              quiz: model,
              id: 'a',
              level: 1,
              answer: '테스트',
            ),
          ],
        ),
      );
      await tester.pump();
    }
    expect(find.text('혼자만 보세요!'), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('게임 계속하기'));
    await tester.pumpAndSettle();
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_playable',
    ]);
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('종료하기'));
    await tester.pumpAndSettle();
    expect(find.text('테스트 홈'), findsOneWidget);
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_playable',
      'game_exit',
    ]);
    expect(source.ids, [41]);
    expect(ad.starts, [1]);
  });

  testWidgets('지원하지 않는 퀴즈는 업데이트를 안내하고 시작하지 않는다', (tester) async {
    await mount(
      tester,
      const StartQuizDialog(
        model: QuizModel(
          id: 33,
          title: '새 유형',
          subTitle: '',
          desc: '',
          type: null,
          group: QuizGroup.other,
        ),
      ),
    );
    expect(find.textContaining('업데이트'), findsOneWidget);
    expect(find.text('게임 설정하기'), findsNothing);
    expect(find.text('시작하기'), findsNothing);
    expect(source.ids, isEmpty);
    expect(ad.starts, isEmpty);
  });

  testWidgets('잘못된 설정 경로에서는 시작하지 않고 복귀를 안내한다', (tester) async {
    container.read(selectedQuizProvider.notifier).state = quiz(
      100,
      QuizType.reaction,
    );
    await mount(tester, const SetTimeScreen());
    expect(find.text('퀴즈를 다시 선택해 주세요.'), findsOneWidget);
    expect(find.text('시작하기'), findsNothing);
    expect(ad.starts, isEmpty);
    expect(source.ids, isEmpty);
  });

  testWidgets('좁은 화면과 큰 글자에서 난이도 랜덤을 다시 선택하고 3초부터 조절한다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(
      tester.platformDispatcher.clearTextScaleFactorTestValue,
    );
    addTearDown(tester.view.reset);
    container.read(selectedQuizProvider.notifier).state = quiz(100);
    await mount(tester, const SetLevelScreen());
    Future<void> select(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    for (final (label, level) in [
      ('쉬움', 1),
      ('보통', 2),
      ('어려움', 3),
      ('랜덤', null),
    ]) {
      await select(find.text(label));
      expect(container.read(levelProvider), level);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    }
    await tester.tap(find.text('다음'));
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    expect(find.byType(SetLevelScreen), findsOneWidget);
    expect(source.ids, isEmpty);
    await select(find.text('다음'));
    expect(find.text('00:05').hitTestable(), findsOneWidget);
    expect(find.text('3초'), findsNothing);
    for (final seconds in [10, 15, 5]) {
      await select(find.text('$seconds초'));
      expect(
        container.read(timeViewModelProvider).inSeconds,
        seconds,
      );
    }
    await select(find.byTooltip('제한 시간 줄이기'));
    await select(find.byTooltip('제한 시간 줄이기'));
    await select(find.byTooltip('제한 시간 줄이기'));
    expect(container.read(timeViewModelProvider).inSeconds, 3);
    await select(find.byTooltip('제한 시간 늘리기'));
    expect(container.read(timeViewModelProvider).inSeconds, 4);
    await select(find.text('시작하기'));
    final round = container.read(quizRoundProvider)!;
    expect(round.level, isNull);
    expect(round.duration, const Duration(seconds: 4));
    expect(source.ids, [100]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('단계 탭·스와이프·시스템 뒤로가기에서 경로와 설정을 유지한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    container.read(selectedQuizProvider.notifier).state = quiz(100);
    await mount(tester, const SetLevelScreen());
    final route = ModalRoute.of(tester.element(find.text('난이도 선택')));
    await expectLater(
      tester,
      meetsGuideline(labeledTapTargetGuideline),
    );
    await tester.tap(find.text('어려움'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('설정 2단계 중 2단계, 한 문제당 시간'));
    await tester.pumpAndSettle();
    await expectLater(
      tester,
      meetsGuideline(labeledTapTargetGuideline),
    );
    expect(
      ModalRoute.of(tester.element(find.text('한 문제당 시간'))),
      same(route),
    );
    await tester.tap(find.text('15초'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('난이도 선택'), findsOneWidget);
    expect(container.read(levelProvider), 3);
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('00:15'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('설정 2단계 중 1단계, 난이도 선택'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('00:15'), findsOneWidget);
    expect(source.ids, isEmpty);
    expect(ad.starts, isEmpty);
    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    expect(source.ids, [100]);
    expect(container.read(quizRoundProvider)?.level, 3);
    expect(
      container.read(quizRoundProvider)?.duration,
      const Duration(seconds: 15),
    );
  });

  testWidgets('태블릿 시간 조절 버튼이 숫자 양옆에 있고 패스와 시간을 유지한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(744, 1133);
    addTearDown(tester.view.reset);
    container.read(selectedQuizProvider.notifier).state = quiz(
      100,
      QuizType.pass,
    );
    await mount(tester, const SetPassScreen());
    await tester.tap(find.text('5회'));
    await tester.pump();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    final time = tester.getRect(find.text('03:00'));
    final minus = tester.getRect(find.byTooltip('게임 시간 줄이기'));
    final plus = tester.getRect(find.byTooltip('게임 시간 늘리기'));
    expect(time.left - minus.right, inInclusiveRange(8, 24));
    expect(plus.left - time.right, inInclusiveRange(8, 24));
    await tester.tap(find.text('2분'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    expect(container.read(passViewModelProvider).passCount, 5);
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('02:00'), findsOneWidget);
    expect(source.ids, isEmpty);
    expect(ad.starts, isEmpty);
  });

  testWidgets('가로에서 시작 후 전면 광고 중 세로로 돌아와도 카운트다운은 한 번만 연다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1133, 744);
    addTearDown(tester.view.reset);
    ad.deferCompletion = true;
    container.read(selectedQuizProvider.notifier).state = quiz(
      100,
      QuizType.pass,
    );
    await mount(tester, const SetPassScreen());
    await tester.tap(find.text('시작하기'));
    await tester.pump();
    tester.view.physicalSize = const Size(744, 1133);
    await tester.pumpAndSettle();
    expect(find.text('다음'), findsOneWidget);
    ad.continuations.single();
    ad.continuations.single();
    await tester.pumpAndSettle();
    expect(find.text('countdown'), findsOneWidget);
    expect(source.ids, [100]);
    expect(ad.starts, hasLength(1));
  });

  testWidgets('회전 시 패스와 시간이 함께 보이고 세로로 복귀하면 시간 단계가 유지된다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(744, 1133);
    addTearDown(tester.view.reset);
    container.read(selectedQuizProvider.notifier).state = quiz(
      100,
      QuizType.pass,
    );
    await mount(tester, const SetPassScreen());
    await tester.tap(find.text('5회'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1133, 744);
    await tester.pumpAndSettle();
    expect(find.text('다음'), findsNothing);
    expect(
      tester.getCenter(find.text('5회')).dx,
      lessThan(tester.getCenter(find.text('2분')).dx),
    );
    await tester.tap(find.text('2분'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(744, 1133);
    await tester.pumpAndSettle();
    expect(find.text('02:00'), findsOneWidget);
    expect(find.text('시작하기'), findsOneWidget);
    expect(container.read(passViewModelProvider).passCount, 5);
  });

  testWidgets('세로에서 패스 0회로 총 시간을 분 단위로 선택하고 10초씩 조절한다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    container.read(selectedQuizProvider.notifier).state = quiz(
      100,
      QuizType.pass,
    );
    await mount(tester, const SetPassScreen());
    expect(find.text('1회'), findsNothing);
    for (final passes in [5, 3, 0]) {
      await tester.tap(find.text('$passes회'));
      await tester.pump();
      expect(container.read(passViewModelProvider).passCount, passes);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('전체 시간'), findsOneWidget);
    expect(find.text('1분'), findsNothing);
    for (final minutes in [2, 3, 5]) {
      await tester.tap(find.text('$minutes분'));
      await tester.pump();
      expect(
        container.read(timeViewModelProvider),
        Duration(minutes: minutes),
      );
    }
    await tester.tap(find.byTooltip('게임 시간 줄이기'));
    await tester.pump();
    expect(find.text('04:50'), findsOneWidget);
    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    final round = container.read(quizRoundProvider)!;
    expect(round.passes, 0);
    expect(round.duration, const Duration(minutes: 4, seconds: 50));
    expect(source.ids, [100]);
  });

  testWidgets('라이어 인원을 같은 화면에서 조절하고 참여자 감소 시 상한과 시작값을 갱신한다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(744, 1133);
    addTearDown(tester.view.reset);
    container.read(selectedQuizProvider.notifier).state = quiz(
      100,
      QuizType.liar,
    );
    await mount(tester, const PlayerScreen());
    final model = container.read(liarCountProvider.notifier);
    model.setPlayers(2);
    model.setCount(0);
    expect(container.read(playerViewModelProvider), 3);
    expect(container.read(liarCountProvider), 1);
    model.setPlayers(31);
    model.setCount(30);
    await tester.pump();
    expect(find.text('30'), findsOneWidget);
    expect(find.text('29'), findsOneWidget);
    await tester.tap(find.byTooltip('참여 인원 줄이기'));
    await tester.pump();
    expect(container.read(liarCountProvider), 28);
    await tester.tap(find.byTooltip('라이어 줄이기'));
    await tester.pump();
    await tester.tap(find.text('게임 시작'));
    await tester.pumpAndSettle();
    final round = container.read(quizRoundProvider)!;
    expect(round.players, 29);
    expect(round.liars, 27);
    expect(source.ids, [100]);
  });

  for (final wishlist in [false, true]) {
    for (final type in QuizType.values) {
      testWidgets('홈·찜 실제 카드에서 시작을 한 번만 확정한다 (찜 $wishlist, $type)', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({
          'wishlist': <String>['100'],
        });
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(480, 920);
        addTearDown(tester.view.reset);
        final items = [quiz(100, type)];
        await mount(
          tester,
          wishlist
              ? WishlistScreen(items)
              : CustomScrollView(slivers: [QuizSuccessView(items)]),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String label) async {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
        }

        await tap('test');
        expect(find.byType(StartQuizDialog), findsOneWidget);
        await tester.tap(find.byTooltip('닫기'));
        await tester.pumpAndSettle();
        expect(source.ids, isEmpty);
        expect(ad.starts, isEmpty);
        await tap('test');
        if (type != QuizType.reaction) {
          await tap('게임 설정하기');
          if (type == QuizType.liar) {
            expect(find.text('참여 인원'), findsOneWidget);
            expect(find.text('라이어'), findsOneWidget);
          } else if (type == QuizType.senseTimer) {
            expect(find.text('목표 시간'), findsOneWidget);
            expect(find.text('랜덤'), findsNothing);
            expect(find.text('다음'), findsNothing);
            expect(find.text('00:05'), findsOneWidget);
            await tap('3초');
            expect(find.text('00:03'), findsOneWidget);
            await tap('10초');
            expect(find.text('00:10'), findsOneWidget);
          } else {
            if (type == QuizType.pass) {
              expect(
                container.read(passViewModelProvider).passCount,
                3,
              );
            } else {
              expect(find.text('랜덤'), findsOneWidget);
              expect(container.read(levelProvider), isNull);
            }
            await tap('다음');
            expect(
              find.text(type == QuizType.pass ? '03:00' : '00:05'),
              findsOneWidget,
            );
          }
        }
        expect(source.ids, isEmpty);
        expect(find.textContaining('전면 광고'), findsNothing);
        ad.deferCompletion = true;
        final confirm = find.text(
          type == QuizType.liar ? '게임 시작' : '시작하기',
        );
        await tester.tap(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(ad.starts, [1]);
        expect(find.text('countdown'), findsNothing);
        ad.continuations.single();
        ad.continuations.single();
        await tester.pumpAndSettle();
        expect(find.text('countdown'), findsOneWidget);
        expect(source.ids, [100]);
        expect(
          events.single['entry'],
          wishlist ? 'wishlist' : 'home',
        );
        expect(events.single['quiz_type'], type.name);
      });
    }
  }

  for (final type in [QuizType.liar, QuizType.question]) {
    testWidgets('설정 확정 후 광고가 열려 있으면 대기하고 닫힌 뒤 한 번 이동한다 ($type)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 920));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      ad.deferCompletion = true;
      final liar = type == QuizType.liar;
      container.read(selectedQuizProvider.notifier).state = quiz(
        33,
        type,
      );
      if (!liar) container.read(levelProvider.notifier).state = 2;
      await mount(
        tester,
        liar ? const PlayerScreen() : const SetTimeScreen(),
      );
      expect(find.textContaining('전면 광고'), findsNothing);
      final button = find.text(liar ? '게임 시작' : '시작하기');
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      expect(find.text('countdown'), findsNothing);
      expect(source.ids, [33]);
      if (!liar) expect(container.read(quizRoundProvider)?.level, 2);
      ad.continuations.single();
      ad.continuations.single();
      await tester.pumpAndSettle();
      expect(find.text('countdown'), findsOneWidget);
    });
  }

  testWidgets(
    'reaction initial cancel is zero, confirm and duplicate callback count once',
    (tester) async {
      await mount(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => StartQuizDialog(
                model: quiz(100, QuizType.reaction),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(source.ids, isEmpty);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      ad.deferCompletion = true;
      await tester.tap(find.text('시작하기'));
      await tester.tap(find.text('시작하기'));
      ad.continuations.single();
      ad.continuations.single();
      await tester.pumpAndSettle();
      expect(source.ids, [100]);
      expect(find.text('countdown'), findsOneWidget);
      expect(ad.starts, [1]);
    },
  );

  testWidgets('반응속도는 다시 한 판 연타와 지연된 광고 콜백에도 측정을 한 번 초기화한다', (
    tester,
  ) async {
    container.read(selectedQuizProvider.notifier).state = quiz(
      100,
      QuizType.reaction,
    );
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    container
        .read(quizRoundProvider.notifier)
        .start(onContinue: proceed);
    ad.deferCompletion = true;
    await mount(tester, const ReactionRateScreen());
    Future<void> finishGame() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 5));
        await tester.tap(find.byKey(const Key('reaction-pad')));
        await tester.pump();
        if (i < 4) {
          await tester.tap(find.text('다음 회차'));
          await tester.pump();
        }
      }
      await tester.pump();
    }

    await finishGame();
    expect(source.ids, [100]);
    await tester.tap(find.text('다시 한 판'));
    await tester.tap(find.text('다시 한 판'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(source.ids, [100, 100]);
    expect(ad.starts, [1, 2]);
    expect(
      container.read(reactionViewModelProvider).isComplete,
      isTrue,
    );
    ad.continuations.last();
    ad.continuations.last();
    await tester.pump();
    final reset = container.read(reactionViewModelProvider);
    expect(reset.currentStep, 1);
    expect(reset.resultList, isEmpty);
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_playable',
      'game_completed',
      'result_viewed',
      'game_start_confirmed',
      'game_playable',
      'replay_started',
    ]);
    expect(events[4]['entry'], 'replay');
    expect(events.last['source_round_id'], 1);
    await finishGame();
    await tester.tap(find.text('다시 한 판'));
    await tester.pump();
    expect(source.ids, [100, 100, 100]);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}
