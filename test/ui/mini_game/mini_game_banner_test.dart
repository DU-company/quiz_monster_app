import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_screen.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_sound.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_settings_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/ball_machine.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_board.dart';
import 'package:quiz_monster/ui/mini_game/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_view_model.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/sense_timer_screen.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/view_model/sense_timer_view_model.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_screen.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_sound.dart';
import 'package:quiz_monster/ui/mini_game/throw/widgets/throw_painter.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource;
import '../ad/fake_banner.dart';

void main() {
  const phone = Size(390, 844);
  const tablet = Size(1133, 744);
  late ProviderContainer app;
  late FakeBannerSdk sdk;
  late FakeStatisticsSource stats;
  late List<Map<String, Object>> events;

  Future<void> mount(
    WidgetTester tester,
    Widget screen, {
    Size size = phone,
    bool enabled = true,
    bool adFree = false,
    bool available = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    sdk = FakeBannerSdk();
    stats = FakeStatisticsSource();
    events = [];
    app = ProviderContainer.test(
      overrides: [
        interstitialAdLoaderProvider.overrideWithValue(null),
        interstitialAdFreeProvider.overrideWithValue(adFree),
        monetizationSettingsProvider.overrideWithValue(
          AsyncData({
            if (enabled) MonetizationFeature.miniGameBanner,
          }),
        ),
        bannerAdSdkProvider.overrideWithValue(
          available ? sdk.sdk : null,
        ),
        bannerWidgetBuilderProvider.overrideWithValue(sdk.widget),
        quizStatisticsDataSourceProvider.overrideWithValue(stats),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async => events.add(event),
        )),
        drawSoundProvider.overrideWith(
          (ref, game) => (play: (_) {}, stop: () {}),
        ),
        throwSoundProvider.overrideWith(
          (ref, game) => (play: (_) {}, stop: () {}),
        ),
      ],
    );
    for (final game in DrawGame.values) {
      app.read(drawSettingsProvider(game).notifier).update((
        entries: ['참가자A', '참가자B', '참가자C'],
        multipliers: game == DrawGame.wheel ? [1, 1, 1] : [],
      ));
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: MaterialApp(
          home: screen,
          routes: {'/yut': (_) => const YutScreen()},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in [phone, tablet]) {
    for (final (screen, padKey) in const [
      (ReactionRateScreen(), 'reaction-pad'),
      (SenseTimerScreen(), 'sense-timer-pad'),
    ]) {
      testWidgets('$padKey $size 측정·결과·재시작에 같은 배너를 유지한다', (
        tester,
      ) async {
        await mount(tester, screen, size: size);
        final ad = sdk.ads.single..loaded();
        await tester.pump();
        final banner = find.byKey(ObjectKey(ad));
        final rect = tester.getRect(banner);
        final pad = find.byKey(Key(padKey));
        for (var i = 0; i < 5; i++) {
          if (i > 0 || screen is SenseTimerScreen) {
            await tester.tap(find.text(i == 0 ? '시작' : '다음 회차'));
            await tester.pump();
          }
          await tester.pump(const Duration(seconds: 5));
          await tester.pump(const Duration(milliseconds: 200));
          expect(
            tester.getRect(banner).overlaps(tester.getRect(pad)),
            isFalse,
          );
          await tester.tap(pad);
          await tester.pump();
          expect(tester.getRect(banner), rect);
        }
        expect(
          find.byKey(const Key('measurement-result')),
          findsOneWidget,
        );
        expect(stats.miniGames, hasLength(1));
        await tester.tap(find.text('다시 한 판'));
        await tester.pumpAndSettle();
        expect(tester.getRect(banner), rect);
        expect(sdk.ads, [ad]);
        expect(ad.disposals, 0);
        expect(stats.ids, isEmpty);
        expect(app.read(quizRoundProvider), isNull);
        // 실제 화면을 나갈 때처럼 앱의 ProviderScope는 남긴다.
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: app,
            child: const SizedBox.shrink(),
          ),
        );
        await tester.pumpAndSettle();
        expect(app.exists(reactionViewModelProvider), isFalse);
        expect(app.exists(senseTimerViewModelProvider), isFalse);
        expect(ad.disposals, 1);
      });
    }
  }

  Finder board(Widget screen) {
    if (screen is WheelScreen) return find.byType(WheelBoard);
    if (screen is BallDrawScreen) return find.byType(BallMachine);
    return find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is ThrowPainter,
    );
  }

  for (final (screen, label) in const [
    (DiceScreen(), '굴리기'),
    (YutScreen(), '던지기'),
    (WheelScreen(), '돌림판 돌리기'),
    (BallDrawScreen(), '공 뽑기'),
  ]) {
    testWidgets('$label 반복 시 상단 배너와 조작 위치를 유지하고 실행과 광고를 분리 집계한다', (
      tester,
    ) async {
      await mount(tester, screen);
      final action = find.text(label);
      final button = tester.getRect(action);
      final ad = sdk.ads.single..loaded();
      await tester.pump();
      final banner = find.byKey(ObjectKey(ad));
      final rect = tester.getRect(banner);
      expect(
        rect.top,
        greaterThan(tester.getRect(find.byType(AppBar)).bottom),
      );
      expect(
        rect.bottom,
        lessThan(tester.getRect(board(screen)).top),
      );
      expect(tester.getRect(action), button);
      ad
        ..impression()
        ..paid();
      for (var i = 0; i < 2; i++) {
        await tester.tap(action);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.getRect(banner), rect);
        await tester.pumpAndSettle();
        expect(tester.getRect(banner), rect);
        expect(tester.getRect(action), button);
      }
      expect(sdk.largeRequests, [false]);
      expect(sdk.ads, [ad]);
      expect(stats.ids, isEmpty);
      expect(stats.miniGames, hasLength(2));
      expect(app.read(quizRoundProvider), isNull);
      expect(events.map((e) => e['event']), [
        'ad_load_started',
        'ad_loaded',
        'ad_impression',
        'ad_paid',
      ]);
      for (final event in events) {
        expect(event['placement'], 'miniGameBanner');
        expect(event.containsKey('round_id'), isFalse);
        expect(event.toString(), isNot(contains('참가자')));
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(ad.disposals, 1);
    });

    testWidgets('$label 상태바를 반복해서 내려도 같은 배너가 같은 자리에 남는다', (
      tester,
    ) async {
      await mount(tester, screen);
      final ad = sdk.ads.single..loaded();
      await tester.pump();
      final banner = find.byKey(ObjectKey(ad));
      final element = tester.element(banner);
      final rect = tester.getRect(banner);
      for (var i = 0; i < 2; i++) {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          final inset = state == AppLifecycleState.inactive
              ? 48.0
              : 0.0;
          tester.view.padding = FakeViewPadding(top: inset);
          tester.view.viewPadding = FakeViewPadding(top: inset);
          await tester.pumpAndSettle();
          expect(tester.element(banner), same(element));
          expect(tester.getRect(banner), rect);
        }
      }
      expect(sdk.ads, [ad]);
      expect(ad.loads, 1);
      expect(ad.disposals, 0);
    });

    testWidgets('$label 가로 진행 중 왼쪽 배너와 오른쪽 하단 버튼을 고정한다', (
      tester,
    ) async {
      const safeArea = FakeViewPadding(top: 24, bottom: 20);
      tester.view.padding = safeArea;
      tester.view.viewPadding = safeArea;
      await mount(tester, screen, size: tablet);
      final divider = tester.getRect(
        find.byType(VerticalDivider).first,
      );
      final ad = sdk.ads.single..loaded();
      await tester.pump();
      final banner = find.byKey(ObjectKey(ad));
      final bounds = tester.getRect(banner);

      void checkPanel(String action) {
        final button = find.widgetWithText(PrimaryButton, action);
        final rect = tester.getRect(button);
        expect(rect.left, greaterThan(divider.center.dx));
        expect(rect.bottom, closeTo(divider.bottom, .5));
        expect(tester.getRect(banner), bounds);
        expect(sdk.ads, [ad]);
        expect(ad.disposals, 0);
      }

      checkPanel(label);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      checkPanel(label);
      if (screen is BallDrawScreen) {
        await tester.tap(find.text('추첨 내역 1개'));
        await tester.pumpAndSettle();
        checkPanel('내역 초기화');
        await tester.tap(find.byTooltip('닫기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('이름 편집'));
        await tester.pumpAndSettle();
        checkPanel('완료');
      }
    });

    testWidgets('$label 가로에서는 왼쪽 게임판 아래에만 배치하고 회전 시 크기를 다시 맞춘다', (
      tester,
    ) async {
      await mount(tester, screen, size: tablet);
      final ad = sdk.ads.single..loaded();
      await tester.pump();
      final rect = tester.getRect(find.byKey(ObjectKey(ad)));
      expect(
        rect.top,
        greaterThan(tester.getRect(board(screen)).bottom),
      );
      expect(
        rect.right,
        lessThan(
          tester
              .getRect(find.byType(VerticalDivider).first)
              .center
              .dx,
        ),
      );
      expect(rect.height, lessThanOrEqualTo(90));
      tester.view.physicalSize = const Size(744, 1133);
      await tester.pumpAndSettle();
      expect(ad.disposals, 1);
      expect(sdk.ads, hasLength(2));
      final portrait = sdk.ads.last..loaded();
      await tester.pump();
      expect(
        tester.getRect(find.byKey(ObjectKey(portrait))).bottom,
        lessThan(tester.getRect(board(screen)).top),
      );
      expect(sdk.largeRequests, [false, false]);
    });
  }

  for (final reason in ['작은 화면', '설정 끔', '광고 제거', 'SDK 없음']) {
    testWidgets('$reason 상태에서는 미니게임 배너를 요청하지 않는다', (tester) async {
      await mount(
        tester,
        const DiceScreen(),
        size: reason == '작은 화면' ? const Size(320, 568) : phone,
        enabled: reason != '설정 끔',
        adFree: reason == '광고 제거',
        available: reason != 'SDK 없음',
      );
      expect(sdk.largeRequests, isEmpty);
      expect(find.byType(AdaptiveBanner), findsNothing);
      expect(find.text('굴리기').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('추첨 내역을 보는 중에 로드된 배너도 같은 게임에서 유지한다', (tester) async {
    await mount(tester, const BallDrawScreen());
    final pending = sdk.ads.single;
    await tester.tap(find.text('공 뽑기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('추첨 내역 1개'));
    await tester.pumpAndSettle();
    pending.loaded();
    await tester.pump();
    final banner = find.byKey(ObjectKey(pending));
    final element = tester.element(banner);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.element(banner), same(element));
    expect(pending.disposals, 0);
    expect(sdk.ads, [pending]);
    expect(find.text('추첨 내역 1개'), findsOneWidget);
    expect(stats.ids, isEmpty);
  });

  for (final loaded in [true, false]) {
    testWidgets('주사위 → 윷 → 주사위 전환마다 광고를 새로 요청한다 (최초 로드 완료 $loaded)', (
      tester,
    ) async {
      await mount(tester, const DiceScreen());
      final first = sdk.ads.single;
      if (loaded) first.loaded();
      await tester.pump();
      final nav = tester.state<NavigatorState>(
        find.byType(Navigator),
      );
      nav.pushNamed('/yut');
      await tester.pumpAndSettle();
      await tester.pump(Duration.zero);
      expect(first.disposals, 1);
      expect(sdk.ads, hasLength(2));
      final second = sdk.ads.last..loaded();
      await tester.pump();
      expect(find.byKey(ObjectKey(second)), findsOneWidget);
      final before = events.length;
      first
        ..loaded()
        ..impression()
        ..paid();
      await tester.pump();
      expect(events, hasLength(before));
      nav.pop();
      await tester.pumpAndSettle();
      expect(second.disposals, 1);
      expect(sdk.ads, hasLength(3));
      final third = sdk.ads.last..loaded();
      await tester.pump();
      expect(find.text('굴리기'), findsOneWidget);
      expect(find.byKey(ObjectKey(third)), findsOneWidget);
      expect(third.disposals, 0);
    });
  }

  testWidgets('광고 로드 실패와 재시도 중에도 주사위 조작 위치는 유지된다', (tester) async {
    await mount(tester, const DiceScreen());
    final button = find.text('굴리기');
    final before = tester.getRect(button);
    sdk.ads.single.fail();
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.getRect(button), before);
    expect(sdk.ads, hasLength(2));
    sdk.ads.last.loaded();
    await tester.pump();
    expect(tester.getRect(button), before);
    expect(stats.ids, isEmpty);
  });

  for (final screen in [
    const WheelScreen(),
    const BallDrawScreen(),
  ]) {
    for (final size in [phone, tablet]) {
      testWidgets(
        '${screen.runtimeType} 편집과 키보드 전환 중 배너 객체와 영역 유지 $size',
        (tester) async {
          tester.view.viewPadding = const FakeViewPadding(
            top: 44,
            bottom: 24,
          );
          tester.view.padding = const FakeViewPadding(
            top: 44,
            bottom: 24,
          );
          await mount(tester, screen, size: size);
          final ad = sdk.ads.single..loaded();
          await tester.pump();
          final banner = find.byKey(ObjectKey(ad));
          final rect = tester.getRect(banner);
          final element = tester.element(banner);
          Future<void> check() async {
            await tester.pumpAndSettle();
            expect(tester.element(banner), same(element));
            expect(tester.getRect(banner), rect);
            expect(sdk.ads, [ad]);
            expect(ad.loads, 1);
            expect(ad.disposals, 0);
          }

          if (size == phone || screen is BallDrawScreen) {
            await tester.tap(
              find.text(screen is WheelScreen ? '편집' : '이름 편집'),
            );
            await check();
          }
          await tester.tap(find.byType(TextField));
          for (final bottom in [180.0, 330.0, 0.0, 290.0, 0.0]) {
            tester.view.viewInsets = FakeViewPadding(bottom: bottom);
            tester.view.padding = FakeViewPadding(
              top: 44,
              bottom: bottom == 0 ? 24 : 0,
            );
            await check();
            expect(
              find.byType(TextField).hitTestable(),
              findsOneWidget,
            );
            if (size == phone) {
              final preview = tester.getRect(board(screen));
              expect(
                preview.bottom,
                lessThanOrEqualTo(
                  tester.getTopLeft(find.byType(BottomSheet)).dy,
                ),
              );
              expect(preview.height, greaterThan(0));
            } else {
              final button = find.widgetWithText(
                PrimaryButton,
                screen is WheelScreen ? '돌림판 돌리기' : '완료',
              );
              expect(
                tester.getRect(button).bottom,
                lessThanOrEqualTo(size.height - bottom),
              );
            }
          }
          if (size == phone) {
            expect(find.text('완료'), findsNothing);
            await tester.tapAt(tester.getCenter(board(screen)));
            await check();
            expect(find.byType(BottomSheet), findsNothing);
          } else if (screen is BallDrawScreen) {
            await tester.tap(find.text('완료'));
            await check();
          }
        },
      );
    }
  }
}
