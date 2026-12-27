import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/service/quiz_icon_cache.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_view_model.dart';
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
  testWidgets('모두 확인한 뒤 공개를 취소할 수 있고 라운드 마치기만 완료로 기록한다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final events = <Map<String, Object>>[];
    final source = FakeStatisticsSource();
    const maskUrl = 'https://quiz.example/mask.svg';
    final maskRequests = <Uri>[];
    final icons = MockClient((request) async {
      maskRequests.add(request.url);
      return http.Response(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
        '<path d="M2 6H22V16H2Z"/></svg>',
        200,
        headers: {'content-type': 'image/svg+xml'},
      );
    });
    addTearDown(icons.close);
    final container = ProviderContainer(
      overrides: [
        liarMaskUrlProvider.overrideWithValue(maskUrl),
        quizIconCacheProvider.overrideWithValue(
          QuizIconCache(client: icons),
        ),
        quizStatisticsDataSourceProvider.overrideWithValue(source),
        interstitialAdViewModelProvider.overrideWith(_SkipAd.new),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async => events.add(event),
        )),
      ],
    );
    addTearDown(container.dispose);
    final model = quiz(41, QuizType.liar);
    container.read(selectedQuizProvider.notifier).state = model;
    container.read(liarCountProvider.notifier)
      ..setCount(2)
      ..onStart(() {});
    final rounds = container.read(quizRoundProvider.notifier);
    final id = container.read(quizRoundProvider)!.id;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => DefaultLayout(
            backgroundColor: Colors.white,
            needPadding: false,
            child: LiarGameScreen(
              title: '라이어 게임',
              items: [
                LiarQuizDetailModel(
                  quiz: model,
                  id: 'a',
                  level: 1,
                  answer: '포도',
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
          path: '/count',
          name: TimeCountScreen.routeName,
          builder: (_, _) => const Scaffold(body: Text('새 판 준비')),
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
    rounds.playable(id);
    final watchRoles = container.listen(
      liarViewModelProvider,
      (_, _) {},
    );
    final roles = watchRoles.read();
    expect(roles, hasLength(2));

    Future<void> tap(String text, {bool twice = false}) async {
      await tester.tap(find.text(text));
      if (twice) await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 3; i++) {
      final label = i == 2 ? '토론 시작' : '누르고 다음사람에게';
      final footer = find.widgetWithText(OutlinedButton, label);
      expect(container.read(currentIndexProvider), i);
      expect(find.text('라운드 마치기'), findsNothing);
      expect(find.text('내 역할 보기'), findsNothing);
      expect(tester.widget<OutlinedButton>(footer).onPressed, isNull);
      await tap(label);
      expect(container.read(currentIndexProvider), i);
      expect(container.read(showAnswerProvider), isFalse);
      expect(find.text('${i + 1}번 플레이어'), findsOneWidget);
      expect(find.text('포도', skipOffstage: false), findsNothing);
      expect(find.text('라이어', skipOffstage: false), findsNothing);
      expect(find.byType(QuizTopicIcon), findsNothing);
      await tap('눌러서 확인', twice: true);
      expect(
        tester.widget<OutlinedButton>(footer).onPressed,
        isNotNull,
      );
      expect(
        find.text('라이어'),
        roles.contains(i) ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('포도'),
        roles.contains(i) ? findsNothing : findsOneWidget,
      );
      expect(
        find.byType(QuizTopicIcon),
        roles.contains(i) ? findsOneWidget : findsNothing,
      );
      // 마지막 참가자도 공개된 카드를 다시 눌러 토론으로 넘어갈 수 없다.
      await tap(roles.contains(i) ? '라이어' : '포도', twice: true);
      expect(container.read(currentIndexProvider), i);
      expect(container.read(showAnswerProvider), isTrue);
      expect(find.text('${i + 1}번 플레이어'), findsOneWidget);
      final handoff = tester.getCenter(footer);
      await tester.tapAt(handoff);
      await tester.pump();
      expect(find.text('포도', skipOffstage: false), findsNothing);
      expect(find.text('라이어', skipOffstage: false), findsNothing);
      if (i < 2) {
        await tester.tapAt(handoff);
        await tester.pump();
        expect(container.read(currentIndexProvider), i + 1);
        expect(container.read(showAnswerProvider), isFalse);
      }
      await tester.pumpAndSettle();
    }
    expect(find.text('누가 라이어일까요?'), findsOneWidget);
    final reveal = tester
        .widget<PrimaryButton>(find.byType(PrimaryButton))
        .onPressed!;
    // 첫 탭으로 열린 모달을 다시 탭하지 않고, 같은 콜백이 겹치는 경우를 검사한다.
    reveal();
    reveal();
    await tester.pumpAndSettle();
    expect(
      find.text('라이어를 공개할까요?', skipOffstage: false),
      findsOneWidget,
    );
    await tap('토론 계속하기');
    expect(find.text('라운드 마치기'), findsNothing);
    await tap('라이어 공개');
    await tap('공개하기');
    expect(find.byType(QuizTopicIcon), findsOneWidget);
    expect(maskRequests, [Uri.parse(maskUrl)]);
    final numbers = (roles.toList()..sort())
        .map((i) => '${i + 1}번')
        .join(', ');
    expect(find.textContaining(numbers), findsOneWidget);
    expect(find.textContaining('제시어  포도'), findsOneWidget);
    expect(rounds.resultFor(id), isNull);
    await tap('라운드 마치기', twice: true);
    expect(find.textContaining(numbers), findsOneWidget);
    expect(rounds.resultFor(id)?.liarIndices, roles);
    expect(rounds.resultFor(id)?.word, '포도');
    expect(source.ids, [41]);
    expect(events.map((e) => e['event']), [
      'game_start_confirmed',
      'game_playable',
      'game_completed',
      'result_viewed',
    ]);
    expect(events.toString(), isNot(contains('포도')));

    await tap('다시 한 판');
    expect(find.text('새 판 준비'), findsOneWidget);
    expect(source.ids, [41, 41]);
    expect(container.read(currentIndexProvider), 0);
    expect(container.read(showAnswerProvider), isFalse);
    expect(container.read(playerViewModelProvider), 3);
    expect(container.read(liarCountProvider), 2);
    expect(watchRoles.read(), isNot(same(roles)));
    expect(watchRoles.read(), hasLength(2));
    expect(watchRoles.read(), everyElement(inInclusiveRange(0, 2)));
  });

  testWidgets('작은 화면에서 개인 역할을 본 뒤 앱을 나가거나 뒤로 가면 같은 차례를 다시 가린다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.reset);
    addTearDown(
      tester.platformDispatcher.clearTextScaleFactorTestValue,
    );
    final container = ProviderContainer(
      overrides: [
        liarViewModelProvider.overrideWithValue({1}),
      ],
    );
    addTearDown(container.dispose);
    final model = quiz(41, QuizType.liar);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: DefaultLayout(
            backgroundColor: Colors.white,
            needPadding: false,
            child: LiarGameScreen(
              title: '라이어 게임 [인물과 캐릭터]',
              items: [
                LiarQuizDetailModel(
                  quiz: model,
                  id: 'a',
                  level: 1,
                  answer: '포도',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> reveal() async {
      expect(
        tester
            .widget<PrimaryButton>(find.byType(PrimaryButton))
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('눌러서 확인'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('눌러서 확인'));
      await tester.pumpAndSettle();
      expect(find.text('포도'), findsOneWidget);
    }

    await reveal();
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.inactive,
    );
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await tester.pumpAndSettle();
    expect(find.text('포도', skipOffstage: false), findsNothing);
    expect(find.text('1번 플레이어'), findsOneWidget);
    await reveal();
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('게임 계속하기'), findsOneWidget);
    expect(find.text('포도', skipOffstage: false), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('눌러서 확인'), findsOneWidget);
    expect(
      tester
          .widget<PrimaryButton>(find.byType(PrimaryButton))
          .onPressed,
      isNull,
    );
    expect(find.text('1번 플레이어'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
