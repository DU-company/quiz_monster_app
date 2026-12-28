import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/public_good.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/detail/quiz_detail_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/public_good/public_good_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/public_good/widgets/vote_result.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

import '../../data/quiz_models_test.dart' show FakeQuizDataSource;
import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource;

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
  const common = VoteChoice.common;
  const personal = VoteChoice.personal;

  test('3~20명 모든 득표 조합에서 과반수와 익명 처리를 지킨다', () {
    for (var n = 3; n <= 20; n++) {
      for (var votes = 0; votes <= n; votes++) {
        var box = BallotBox(
          PublicGoodSettings(players: n, disclose: false),
        );
        for (var i = 0; i < n; i++) {
          box = box.cast(i < votes ? common : personal);
        }
        expect(box.passed, votes > n / 2);
        expect(box.donation, box.passed ? votes * 1000 : 0);
        expect(box.personal, n - votes);
        expect(box.voters(common), isEmpty);
        expect(box.voters(personal), isEmpty);
        expect(box.cast(personal), same(box));
      }
    }
    expect(const PublicGoodSettings(players: 2).isValid, isFalse);
    expect(const PublicGoodSettings(players: 21).isValid, isFalse);
    expect(
      const PublicGoodSettings(personal: '   ').isValid,
      isFalse,
    );
  });

  test('중복 탭과 지난 차례 입력을 무시하고 개표를 시작해야 결과를 제공한다', () {
    final app = ProviderContainer.test();
    const settings = PublicGoodSettings(players: 3, common: '과자 사기');
    final provider = publicGoodProvider((
      roundId: 1,
      settings: settings,
    ));
    final model = app.read(provider.notifier);
    model.confirm(0);
    expect(app.read(provider).cast, 0);
    model.select(0, personal);
    model.select(0, common);
    model.confirm(0);
    model.select(0, common);
    model.confirm(0);
    model.revealNext();
    expect(app.read(provider).cast, 1);
    expect(app.read(provider).selected, isNull);
    expect(app.read(provider).revealed, isEmpty);
    model.select(1, personal);
    model.confirm(1);
    model.select(2, common);
    model.confirm(2);
    expect(model.result, isNull);
    for (int i = 0; i < 4; i++) {
      model.revealNext();
    }
    expect(
      app.read(provider).revealed,
      unorderedEquals([common, personal, common]),
    );
    expect(model.result!.donation, 0);
    expect(model.result!.voters(common), [1, 3]);
    expect(model.result!.voters(personal), [2]);
  });

  testWidgets('가로 결과에서 두 선택지의 제목과 번호 묶음이 주제를 기준으로 대칭이다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1133, 744);
    addTearDown(tester.view.reset);
    const settings = PublicGoodSettings(players: 4);
    final box = const BallotBox(
      settings,
    ).cast(common).cast(common).cast(personal).cast(personal);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: VoteResult(box: box)),
        ),
      ),
    );
    double x(String label) => tester.getCenter(find.text(label)).dx;
    final middle = x(settings.topic);
    final left = x('공공 선택자 2명');
    final right = x('개인 선택자 2명');
    expect(middle - left, closeTo(right - middle, 0.1));
    expect((x('1번') + x('2번')) / 2, closeTo(left, 0.1));
    expect((x('3번') + x('4번')) / 2, closeTo(right, 0.1));
    expect(x('페널티 · 술 한 잔'), closeTo(right, 0.1));
    expect(
      tester.getCenter(find.text('1번')).dy,
      tester.getCenter(find.text('3번')).dy,
    );
  });

  testWidgets('개인을 고른 사람이 없으면 설정한 개인 페널티도 표시하지 않는다', (tester) async {
    const settings = PublicGoodSettings(players: 3, penalty: '설거지');
    final box = const BallotBox(
      settings,
    ).cast(common).cast(common).cast(common);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: VoteResult(box: box)),
        ),
      ),
    );
    expect(find.text('선택한 사람 없음'), findsOneWidget);
    expect(find.textContaining('설거지'), findsNothing);
    expect(find.textContaining('페널티'), findsNothing);
  });

  for (final wide in [false, true]) {
    testWidgets('인원·주제 설정부터 비밀투표, 개표와 결과까지 (가로 $wide)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = wide
          ? const Size(1133, 744)
          : const Size(360, 640);
      addTearDown(tester.view.reset);
      final data = FakeQuizDataSource([]);
      final stats = FakeStatisticsSource();
      final app = ProviderContainer(
        overrides: [
          quizDataSourceProvider.overrideWithValue(data),
          quizStatisticsDataSourceProvider.overrideWithValue(stats),
          monetizationSettingsProvider.overrideWithValue(
            const AsyncData({}),
          ),
          interstitialAdViewModelProvider.overrideWith(_SkipAd.new),
          countdownBeepProvider.overrideWithValue((
            play: (_) {},
            stop: () {},
          )),
        ],
      );
      addTearDown(app.dispose);
      final quiz = QuizModel.fromEntity(
        QuizEntity.fromJson({
          'id': 950,
          'title': '공공의 이익',
          'subTitle': '비밀투표',
          'desc': '',
          'game_type': 'public_good',
          'quiz_group': 'other',
        }),
      );
      expect(quiz.type, QuizType.publicGood);
      expect(quiz.group, QuizGroup.other);
      app.read(selectedQuizProvider.notifier).state = quiz;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            name: PlayerScreen.routeName,
            builder: (_, _) => const PlayerScreen(),
          ),
          GoRoute(
            path: '/count',
            name: TimeCountScreen.routeName,
            builder: (_, _) => const TimeCountScreen(),
          ),
          GoRoute(
            path: '/play/:qid',
            name: QuizDetailScreen.routeName,
            builder: (_, s) =>
                QuizDetailScreen(int.parse(s.pathParameters['qid']!)),
          ),
          GoRoute(
            path: '/result',
            name: ResultScreen.routeName,
            builder: (_, s) => ResultScreen(roundId: s.extra as int?),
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
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      expect(find.text('게임 방법'), findsNothing);
      expect(find.text('인원 설정'), findsOneWidget);
      await tester.tap(find.byTooltip('참여 인원 줄이기'));
      await tester.pumpAndSettle();
      if (wide) {
        expect(find.byType(SplitLayout), findsOneWidget);
        expect(find.text('다음'), findsNothing);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
      } else {
        await tester.tap(find.byTooltip('참여 인원 줄이기'));
        await tester.pumpAndSettle();
        await tap('다음');
      }
      expect(find.text('주제 설정'), findsOneWidget);
      expect(
        find.text('과반수 필요 (${wide ? 3 : 2}표 이상)'),
        findsOneWidget,
      );
      expect(find.text('투표 결과와 무관'), findsOneWidget);
      expect(find.text('개인의 페널티'), findsOneWidget);
      expect(find.text('결과와 무관하게 개인 선택자만 적용'), findsOneWidget);
      expect(find.text('기부금 면제'), findsOneWidget);
      expect(find.text('술 한 잔'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '내 주제');
      await tap('예시 보기');
      expect(find.text('주제 예시'), findsOneWidget);
      expect(find.text('단체 사진'), findsNothing);
      for (final (topic, penalty) in [
        ('야식비', '포장해 오거나 배달 받으러 나가기'),
        ('아이스크림', '남은 아이스크림 중에서 고르기'),
        ('바비큐', '상차림'),
        ('노래방', '댄스 담당'),
      ]) {
        await tap(topic);
        expect(find.text(penalty), findsOneWidget);
      }
      await tap('뒷정리');
      expect(find.text('함께 청소하고 설거지하기'), findsOneWidget);
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(find.text('내 주제'), findsOneWidget);
      expect(find.text('술 한 잔'), findsOneWidget);

      await tap('예시 보기');
      await tap('뒷정리');
      await tap('이 예시 사용');
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .map((field) => field.controller!.text),
        ['뒷정리', '함께 청소하고 설거지하기', '청소 및 설거지 면제', '쓰레기 버리고 오기(음쓰 포함)'],
      );
      if (wide) {
        expect(find.text('4'), findsOneWidget);
        expect(
          tester.widget<Switch>(find.byType(Switch)).value,
          isFalse,
        );
      }
      await tap('예시 보기');
      expect(find.text('함께 청소하고 설거지하기'), findsNWidgets(2));
      await tap('편의점빵');
      await tap('이 예시 사용');
      expect(find.text('편의점빵'), findsOneWidget);
      expect(stats.ids, isEmpty);
      await tester.enterText(
        find.byType(TextField).last,
        wide ? '    ' : '  뒷정리  ',
      );
      await tester.enterText(find.byType(TextField).first, '   ');
      await tap('게임 시작');
      expect(find.text('내용을 입력해 주세요.'), findsOneWidget);
      expect(stats.ids, isEmpty);
      await tester.enterText(find.byType(TextField).first, '간식 내기');
      await tap('게임 시작');
      expect(stats.ids, [quiz.id]);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(data.lastParams, isNull);
      expect(find.text('간식 내기'), findsOneWidget);
      expect(find.text('1번 플레이어'), findsOneWidget);
      expect(find.text('익명 투표'), findsNothing);
      expect(find.text('결과에서 투표자 번호 공개'), findsNothing);
      final players = wide ? 4 : 3;
      double fontSize(String text) =>
          tester.widget<Text>(find.text(text)).style!.fontSize!;
      expect(fontSize('간식 내기'), greaterThan(fontSize('1번 플레이어')));
      expect(
        fontSize('1번 플레이어'),
        greaterThan(fontSize('1 / $players명')),
      );
      expect(
        tester.getCenter(find.text('1번 플레이어')).dy,
        closeTo(tester.getCenter(find.text('1 / $players명')).dy, 1),
      );
      void checkPenalty() {
        expect(
          find.textContaining('페널티'),
          wide ? findsNothing : findsOneWidget,
        );
        if (!wide) expect(find.text('페널티 · 뒷정리'), findsOneWidget);
      }

      checkPenalty();
      const next = '투표 확정 · 다음 사람에게';
      bool selected() =>
          tester
              .widget<PrimaryButton>(find.byType(PrimaryButton))
              .onPressed !=
          null;
      expect(selected(), isFalse);
      if (wide) {
        expect(
          tester.getCenter(find.text(next)).dx,
          greaterThan(750),
        );
        expect(
          tester.getCenter(find.text(next)).dy,
          greaterThan(620),
        );
      }
      await tap('기부금 면제');
      expect(selected(), isTrue);
      tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await tester.pumpAndSettle();
      expect(selected(), isFalse);
      await tap('1인당 1,000원 기부');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap('게임 계속하기');
      expect(selected(), isFalse);
      for (var seat = 1; seat <= players; seat++) {
        expect(find.text('$seat번 플레이어'), findsOneWidget);
        expect(find.text('$seat / $players명'), findsOneWidget);
        expect(selected(), isFalse);
        await tap(seat.isOdd ? '1인당 1,000원 기부' : '기부금 면제');
        await tap(seat == players ? '투표 확정' : next);
      }
      expect(find.text('투표 완료'), findsOneWidget);
      expect(
        find.byIcon(Icons.lock_outline_rounded),
        findsNWidgets(players),
      );
      await tap('개표 시작');
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 8));
      expect(find.text('개표 중'), findsOneWidget);
      await tap('게임 계속하기');
      if (wide) {
        await tap('결과 바로 보기');
      } else {
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }
      expect(find.text('간식 내기'), findsOneWidget);
      expect(find.text('기부금 면제'), findsOneWidget);
      checkPenalty();
      if (wide) {
        expect(find.text('동점 · 개인만 적용'), findsOneWidget);
        for (final (heading, button) in [
          ('공공 선택자 2명', '설정 변경'),
          ('개인 선택자 2명', '다시 한 판'),
        ]) {
          expect(
            tester.getCenter(find.text(heading)).dx,
            closeTo(tester.getCenter(find.text(button)).dx, 0.1),
          );
        }
        expect(find.text('1번'), findsNothing);
        expect(find.text('무효 · 할 일 없음'), findsOneWidget);
        await tap('설정 변경');
        expect(
          tester
              .widget<TextField>(find.byType(TextField).last)
              .controller!
              .text,
          isEmpty,
        );
        expect(find.text('간식 내기'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(stats.ids, [quiz.id]);
      } else {
        expect(find.text('공공의 이익 성립'), findsOneWidget);
        expect(find.text('총 2,000원'), findsOneWidget);
        expect(find.text('3번'), findsOneWidget);
        await tap('다시 한 판');
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        expect(app.read(quizRoundProvider)?.id, 2);
        expect(stats.ids, [quiz.id, quiz.id]);
        expect(find.text('간식 내기'), findsOneWidget);
        expect(find.text('1번 플레이어'), findsOneWidget);
        checkPenalty();
        expect(selected(), isFalse);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
