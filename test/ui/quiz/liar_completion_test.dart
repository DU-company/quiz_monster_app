import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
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
    final container = ProviderContainer(
      overrides: [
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
            child: LiarGameScreen(
              title: '라이어',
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
      expect(container.read(currentIndexProvider), i);
      expect(find.text('라운드 마치기'), findsNothing);
      await tap('단어 보기');
      expect(
        find.text('포도'),
        roles.contains(i) ? findsNothing : findsOneWidget,
      );
      await tap(i == 2 ? '게임 시작' : '다음 사람', twice: true);
    }
    await tap('토론 끝내고 정답 보기', twice: true);
    await tap('토론을 더 할래요');
    expect(find.text('라운드 마치기'), findsNothing);
    await tap('토론 끝내고 정답 보기');
    await tap('정답 확인');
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

    await tap('한 판 더');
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
}
