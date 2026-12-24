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
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/widgets/dialog/base_confirm_dialog.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_success_view.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/quiz_detail_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_state.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_count_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/replay_dialog.dart';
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
      container
          .read(playerViewModelProvider.notifier)
          .increasePlayer();
      final vm = container.read(liarCountProvider.notifier);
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
          builder: (context, _) => PlayerScreen(
            onNext: () =>
                context.pushNamed(LiarCountScreen.routeName),
          ),
        ),
        GoRoute(
          path: '/liars',
          name: LiarCountScreen.routeName,
          builder: (_, _) => const LiarCountScreen(),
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
    await tester.tap(find.byIcon(Icons.arrow_back_ios));
    await tester.pumpAndSettle();
    await tester.tap(find.text('게임 계속하기'));
    await tester.pumpAndSettle();
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_playable',
    ]);
    await tester.tap(find.byIcon(Icons.arrow_back_ios));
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
          wishlist ? WishlistScreen(items) : QuizSuccessView(items),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String label) async {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
        }

        await tap('test');
        if (type != QuizType.reaction) {
          await tap('시작하기');
          await tap(switch (type) {
            QuizType.liar => '다음',
            QuizType.pass => 'NEXT',
            _ => '난이도 상관없이 플레이',
          });
        }
        expect(source.ids, isEmpty);
        expect(find.textContaining('전면 광고'), findsOneWidget);
        ad.deferCompletion = true;
        await tap(switch (type) {
          QuizType.liar => '게임 시작',
          QuizType.reaction => '시작하기',
          _ => 'START',
        });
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
        liar ? const LiarCountScreen() : const SetTimeScreen(),
      );
      expect(find.textContaining('전면 광고'), findsOneWidget);
      final button = find.text(liar ? '게임 시작' : 'START');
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
      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();
      expect(source.ids, isEmpty);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final confirm = tester
          .widget<BaseConfirmDialog>(find.byType(BaseConfirmDialog))
          .onTapConfirm;
      confirm();
      confirm();
      await tester.pumpAndSettle();
      expect(source.ids, [100]);
      expect(find.text('countdown'), findsOneWidget);
      expect(ad.starts, [1]);
    },
  );

  testWidgets(
    'reaction replay cancellation, duplicate confirmation and measurement steps',
    (tester) async {
      ad.deferCompletion = true;
      container.read(selectedQuizProvider.notifier).state = quiz(
        100,
        QuizType.reaction,
      );
      await tester.binding.setSurfaceSize(const Size(400, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await mount(tester, const ReactionRateScreen());
      final vm = container.read(reactionViewModelProvider.notifier);
      Future<void> finishGame() async {
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(seconds: 5));
          vm.onTapCircle();
          if (i < 4) vm.onTapNext();
        }
        await tester.pump();
      }

      await finishGame();
      await tester.tap(find.text('다시 시작'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('뒤로가기'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(source.ids, isEmpty);
      await tester.tap(find.text('다시 시작'));
      await tester.pump(const Duration(milliseconds: 400));
      final confirm = tester
          .widget<RecationReplayDialog>(
            find.byType(RecationReplayDialog),
          )
          .onTapReplay;
      confirm();
      confirm();
      await tester.pump(const Duration(milliseconds: 400));
      expect(source.ids, [100]);
      expect(ad.starts, [1]);
      await tester.tap(find.text('다시 시작'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RecationReplayDialog), findsNothing);
      expect(source.ids, [100]);
      ad.continuations.single();
      ad.continuations.single();
      await tester.pump();
      expect(
        container.read(reactionViewModelProvider).currentStep,
        1,
      );
      expect(events.map((e) => e['event']), [
        'game_start_confirmed',
        'game_playable',
      ]);
      expect(events.first['entry'], 'replay');
      vm.onTapCircle();
      vm.onTapNext();
      expect(source.ids, [100]);
      vm.resetScreen();
      await finishGame();
      await tester.tap(find.text('다시 시작'));
      await tester.pump(const Duration(milliseconds: 400));
      tester
          .widget<RecationReplayDialog>(
            find.byType(RecationReplayDialog),
          )
          .onTapReplay();
      await tester.pump(const Duration(milliseconds: 400));
      expect(source.ids, [100, 100]);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    },
  );
}
