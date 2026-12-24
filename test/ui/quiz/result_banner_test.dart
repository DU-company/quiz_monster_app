import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_view_model.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_state.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;
import '../ad/fake_banner.dart';

class _Start extends InterstitialAdViewModel {
  final decisions = <int>[];

  @override
  InterstitialStatus build() => InterstitialStatus.idle;

  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) {
    decisions.add(roundId);
    if (roundId == 1 ||
        !ref.read(
          monetizationEnabledProvider(
            MonetizationFeature.interstitial,
          ),
        )) {
      onContinue();
    } else {
      state = InterstitialStatus.showing;
    }
  }
}

class _Quizzes extends QuizViewModel {
  @override
  PaginationState build() =>
      PaginationSuccess(items: [quiz(1), quiz(2)]);
}

void main() {
  const mobile = Size(360, 640);
  const tablet = Size(1024, 1366);
  const insets = FakeViewPadding(
    left: 6,
    top: 24,
    right: 8,
    bottom: 20,
  );
  late ProviderContainer app;
  late AsyncValue<Set<MonetizationFeature>> settings;
  late FakeBannerSdk sdk;
  late _Start start;
  late FakeStatisticsSource starts;

  Future<void> mount(
    WidgetTester tester,
    QuizType type, {
    Size size = mobile,
    bool missing = false,
    PassState? pass,
    FakeBannerSdk? banners,
    bool mutableSettings = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = insets;
    addTearDown(tester.view.reset);
    sdk = banners ?? FakeBannerSdk();
    start = _Start();
    starts = FakeStatisticsSource();
    settings = AsyncData(MonetizationFeature.values.toSet());
    app = ProviderContainer(
      overrides: [
        if (mutableSettings)
          monetizationSettingsProvider.overrideWith((_) => settings),
        bannerAdSdkProvider.overrideWithValue(sdk.sdk),
        bannerWidgetBuilderProvider.overrideWithValue(
          (ad) => ColoredBox(key: ObjectKey(ad), color: Colors.black),
        ),
        interstitialAdViewModelProvider.overrideWith(() => start),
        quizStatisticsDataSourceProvider.overrideWithValue(starts),
        quizViewModelProvider.overrideWith(_Quizzes.new),
      ],
    );
    addTearDown(app.dispose);
    app.read(selectedQuizProvider.notifier).state = quiz(1, type);
    final rounds = app.read(quizRoundProvider.notifier);
    rounds.start(
      duration: const Duration(seconds: 10),
      players: 3,
      liars: 1,
      passes: 1,
      onContinue: () {},
    );
    final id = app.read(quizRoundProvider)!.id;
    if (type != QuizType.reaction) {
      rounds.playable(id);
      if (type == QuizType.image) rounds.imageDisplayed(id, 0);
      if (type == QuizType.question) rounds.lastQuestion(id, 1);
      final completed = rounds.complete(
        id,
        count: 1,
        pass: type == QuizType.pass
            ? pass ?? PassState(itemCount: 1, correctWords: ['사과'])
            : null,
        liarIndices: type == QuizType.liar ? {0} : null,
        word: type == QuizType.liar ? '사과' : null,
      );
      expect(completed, type != QuizType.fly);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: MaterialApp(
          home: type == QuizType.reaction
              ? const DefaultLayout(child: ReactionRateScreen())
              : ResultScreen(roundId: missing ? null : id),
        ),
      ),
    );
    if (type == QuizType.reaction) {
      final vm = app.read(reactionViewModelProvider.notifier);
      for (var i = 1; i <= 5; i++) {
        await tester.pump(const Duration(seconds: 5));
        expect(sdk.ads, isEmpty);
        vm.onTapCircle();
        if (i < 5) vm.onTapNext();
        await tester.pump();
      }
    }
    await tester.pumpAndSettle();
    expect(start.decisions, [1]);
    expect(starts.ids, [1]);
  }

  List<Rect> buttons(WidgetTester tester) => [
    tester.getRect(find.widgetWithText(OutlinedButton, '다시 한 판')),
    tester.getRect(find.widgetWithText(TextButton, '다른 퀴즈 고르기')),
    tester.getRect(find.widgetWithText(OutlinedButton, '홈으로')),
  ];

  for (final type in QuizType.values.where(
    (t) => t != QuizType.fly,
  )) {
    for (final size in [mobile, tablet]) {
      testWidgets('$type $size 결과 배너는 지연·갱신·실패 시에도 버튼과 분리된다', (
        tester,
      ) async {
        await mount(tester, type, size: size);
        final before = buttons(tester);
        final ad = sdk.ads.single;
        final banner = find.byKey(ObjectKey(ad));
        expect(banner, findsNothing);
        await tester.pump(const Duration(seconds: 2));
        ad.loaded();
        await tester.pump();
        expect(banner, findsOneWidget);
        final bounds = tester.getRect(banner);
        expect(
          bounds.width,
          size.width - insets.left - insets.right - 16,
        );
        expect(bounds.height, ad.size.height);
        expect(bounds.left, greaterThanOrEqualTo(insets.left));
        expect(
          bounds.right,
          lessThanOrEqualTo(size.width - insets.right),
        );
        expect(
          bounds.bottom,
          lessThanOrEqualTo(size.height - insets.bottom),
        );
        for (final rect in before) {
          expect(rect.bottom + 8, lessThanOrEqualTo(bounds.top));
        }
        expect(buttons(tester), before);
        ad.loaded();
        await tester.pump();
        expect(tester.getRect(banner), bounds);
        expect(buttons(tester), before);
        ad.fail();
        await tester.pump();
        expect(banner, findsNothing);
        expect(buttons(tester), before);
        expect(ad.disposals, 1);
        await tester.pump(const Duration(seconds: 1));
        expect(sdk.ads, hasLength(2));
        sdk.ads.last.loaded();
        await tester.pump();
        expect(
          tester.getRect(find.byKey(ObjectKey(sdk.ads.last))),
          bounds,
        );
        expect(buttons(tester), before);
        expect(start.decisions, [1]);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final type in QuizType.values.where(
    (type) => type != QuizType.fly,
  )) {
    testWidgets('$type 결과 닫기 확인 중에는 같은 배너를 유지하고 취소해도 다시 요청하지 않는다', (
      tester,
    ) async {
      await mount(tester, type, size: const Size(1133, 744));
      final ad = sdk.ads.single..loaded();
      await tester.pumpAndSettle();
      final banner = find.byKey(ObjectKey(ad));
      final element = tester.element(banner);
      final before = buttons(tester);
      final reaction = type == QuizType.reaction;
      expect(banner.hitTestable(), findsOneWidget);
      final cancel = find.text(reaction ? '게임 계속하기' : '취소');
      final close = reaction
          ? find.byIcon(Icons.arrow_back_ios)
          : find.byTooltip('결과 닫기');
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(cancel, findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      ad.loaded();
      await tester.pump(const Duration(seconds: 5));
      expect(cancel, findsOneWidget);
      expect(ad.disposals, 0);
      expect(tester.element(banner), same(element));
      expect(banner.hitTestable(), findsNothing);
      expect(buttons(tester), before);
      await tester.tapAt(tester.getCenter(banner));
      await tester.pumpAndSettle();
      expect(cancel, findsOneWidget);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(cancel, findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(cancel, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(cancel, findsNothing);
      expect(sdk.ads, hasLength(1));
      expect(ad.loads, 1);
      expect(ad.disposals, 0);
      expect(tester.element(banner), same(element));
      expect(banner.hitTestable(), findsOneWidget);
      expect(starts.ids, [1]);
      expect(start.decisions, [1]);
    });
  }

  testWidgets('라이어 결과창에서 늦게 도착한 배너가 실패하고 재시도해도 종료 확인은 유지된다', (
    tester,
  ) async {
    await mount(tester, QuizType.liar);
    final first = sdk.ads.single;
    await tester.tap(find.byTooltip('결과 닫기'));
    await tester.pumpAndSettle();
    first.loaded();
    await tester.pump();
    expect(find.byKey(ObjectKey(first)), findsOneWidget);
    first.fail();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(first.disposals, 1);
    expect(sdk.ads, hasLength(2));
    final retry = sdk.ads.last..loaded();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('퀴즈 결과를 닫고 홈으로 이동할까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byKey(ObjectKey(retry)), findsOneWidget);
    expect(sdk.ads, hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(retry.disposals, 1);
  });

  testWidgets('시간 종료까지 판정이 없으면 두 단어 목록 모두 비어 있다', (tester) async {
    await mount(
      tester,
      QuizType.pass,
      pass: PassState(timedOut: true),
    );
    expect(find.bySemanticsLabel('0개 중 0개 정답'), findsOneWidget);
    expect(find.text('맞힌 단어'), findsOneWidget);
    expect(find.text('패스한 단어'), findsOneWidget);
    expect(find.text('없음'), findsNWidgets(2));
    expect(find.text('0개'), findsNWidgets(2));
  });

  testWidgets('좁은 화면과 확대 글자에서 긴 결과를 내려도 배너와 버튼은 고정된다', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(
      tester.platformDispatcher.clearTextScaleFactorTestValue,
    );
    await mount(
      tester,
      QuizType.pass,
      size: const Size(320, 568),
      pass: PassState(
        timedOut: true,
        correctWords: List.generate(26, (i) => '제시어 $i'),
        passedWords: ['고슴도치', '코알라'],
      ),
    );
    final ad = sdk.ads.single..loaded();
    await tester.pump();
    final before = buttons(tester);
    final banner = tester.getRect(find.byKey(ObjectKey(ad)));
    expect(find.bySemanticsLabel('28개 중 26개 정답'), findsOneWidget);
    expect(find.text('26개'), findsOneWidget);
    expect(find.text('2개'), findsOneWidget);
    await tester.ensureVisible(find.text('코알라'));
    await tester.pumpAndSettle();
    expect(find.text('코알라').hitTestable(), findsOneWidget);
    expect(buttons(tester), before);
    expect(tester.getRect(find.byKey(ObjectKey(ad))), banner);
    expect(
      before.every((rect) => rect.bottom + 8 <= banner.top),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('크기 계산이 실패해도 결과 확인과 재시작이 가능하다', (tester) async {
    await mount(
      tester,
      QuizType.question,
      size: const Size(320, 568),
      banners: FakeBannerSdk(
        sizeFor: (_) async => throw StateError('size unavailable'),
      ),
    );
    expect(sdk.ads, isEmpty);
    expect(find.bySemanticsLabel('표시한 문제 1개'), findsOneWidget);
    final gap = 568 - insets.bottom - buttons(tester).last.bottom;
    expect(gap, lessThan(110));
    await tester.tap(find.text('다시 한 판'));
    await tester.pumpAndSettle();
    expect(start.decisions, [1, 2]);
  });

  testWidgets('결과 배너를 개별 중단하거나 설정을 잃어도 다시 한 판이 동작한다', (tester) async {
    await mount(tester, QuizType.reaction, mutableSettings: true);
    final ad = sdk.ads.single..loaded();
    await tester.pump();
    const other = {
      MonetizationFeature.countdownBanner,
      MonetizationFeature.interstitial,
    };
    settings = const AsyncData(other);
    app.invalidate(monetizationSettingsProvider);
    await tester.pumpAndSettle();
    expect(ad.disposals, 1);
    expect(find.byKey(ObjectKey(ad)), findsNothing);
    for (final feature in other) {
      expect(app.read(monetizationEnabledProvider(feature)), isTrue);
    }
    settings = AsyncError(StateError('offline'), StackTrace.current);
    app.invalidate(monetizationSettingsProvider);
    await tester.pumpAndSettle();
    expect(sdk.ads, hasLength(1));
    await tester.tap(find.text('다시 한 판'));
    await tester.pump();
    expect(starts.ids, [1, 1]);
    expect(start.decisions, [1, 2]);
    expect(app.read(reactionViewModelProvider).currentStep, 1);
    expect(app.read(reactionViewModelProvider).resultList, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });

  testWidgets('파리와 결과 정보가 유실된 화면에서는 배너를 요청하지 않는다', (tester) async {
    await mount(tester, QuizType.fly);
    expect(sdk.ads, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, QuizType.question, missing: true);
    expect(sdk.ads, isEmpty);
    expect(find.text('다시 한 판'), findsNothing);
  });

  testWidgets('광고 로드 전에도 다른 퀴즈 목록을 열고 닫을 수 있고 시작을 집계하지 않는다', (
    tester,
  ) async {
    await mount(tester, QuizType.question);
    final pending = sdk.ads.single;
    await tester.tap(find.text('다른 퀴즈 고르기'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    pending.loaded();
    await tester.pump();
    expect(find.byKey(ObjectKey(pending)), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(pending.disposals, 1);
    final current = sdk.ads.last..loaded();
    await tester.pump();
    expect(find.byKey(ObjectKey(current)), findsOneWidget);
    await tester.tap(find.text('다른 퀴즈 고르기'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(current.disposals, 1);
    current.loaded();
    await tester.pump();
    expect(find.byKey(ObjectKey(current)), findsNothing);
    expect(sdk.ads, hasLength(3));
    expect(start.decisions, [1]);
    expect(starts.ids, [1]);
  });

  for (final type in [QuizType.question, QuizType.reaction]) {
    testWidgets('$type 다시 한 판의 시작 전 전면 광고가 열리면 배너가 사라진다', (
      tester,
    ) async {
      await mount(tester, type);
      final ad = sdk.ads.single..loaded();
      await tester.pump();
      expect(find.byKey(ObjectKey(ad)), findsOneWidget);
      await tester.tap(find.text('다시 한 판'));
      await tester.pumpAndSettle();
      expect(start.decisions, [1, 2]);
      expect(starts.ids, [1, 1]);
      expect(find.byKey(ObjectKey(ad)), findsNothing);
    });
  }
}
