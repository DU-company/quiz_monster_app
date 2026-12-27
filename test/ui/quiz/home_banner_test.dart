import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_card.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/quiz_statistics_test.dart' show quiz;
import '../ad/fake_banner.dart';

class _ListModel extends QuizViewModel {
  @override
  PaginationState build() => PaginationLoading();

  void show(PaginationState value) => state = value;
}

void main() {
  const home = MonetizationFeature.homeBanner;
  const countdown = MonetizationFeature.countdownBanner;
  const insets = FakeViewPadding(
    top: 20,
    left: 6,
    right: 8,
    bottom: 24,
  );
  late _ListModel model;
  late ProviderContainer app;
  late FakeBannerSdk sdk;
  late AsyncValue<Set<MonetizationFeature>> settings;
  late List<Object?> requests;

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Set<MonetizationFeature> enabled = const {home},
  }) async {
    final fonts = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Medium.ttf'));
    await fonts.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = insets;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    model = _ListModel();
    settings = AsyncData(enabled);
    sdk = FakeBannerSdk();
    requests = [];
    app = ProviderContainer(
      overrides: [
        quizViewModelProvider.overrideWith(() => model),
        interstitialAdLoaderProvider.overrideWithValue(null),
        monetizationSettingsProvider.overrideWith((_) => settings),
        bannerAdSdkProvider.overrideWithValue(sdk.sdk),
        bannerWidgetBuilderProvider.overrideWithValue(sdk.widget),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async {
            if (event['event'] == 'ad_load_started') {
              requests.add(event['placement']);
            }
          },
        )),
      ],
    );
    addTearDown(app.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: const MaterialApp(home: QuizScreen()),
      ),
    );
  }

  Future<void> showList(WidgetTester tester) async {
    model.show(PaginationSuccess(items: [quiz(1)]));
    await tester.pumpAndSettle();
  }

  Finder banner(FakeBanner ad) => find.byKey(ObjectKey(ad));

  testWidgets('목록 로딩·오류·빈 응답과 빈 분류에서는 홈 배너를 요청하지 않는다', (
    tester,
  ) async {
    await mount(tester);
    await tester.pump();
    expect(requests, isEmpty);
    model.show(PaginationError(message: '오류'));
    await tester.pumpAndSettle();
    model.show(PaginationSuccess<QuizModel>(items: []));
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    await tester.tap(find.text('라이어 게임'));
    await tester.pumpAndSettle();
    await showList(tester);
    expect(requests, isEmpty);
    await tester.tap(find.text('맞추기'));
    await tester.pumpAndSettle();
    final ad = sdk.ads.single;
    ad.loaded();
    await tester.pumpAndSettle();
    expect(banner(ad), findsOneWidget);
    await tester.tap(find.text('라이어 게임'));
    await tester.pumpAndSettle();
    expect(banner(ad), findsNothing);
    expect(ad.disposals, 1);
    expect(requests, ['homeBanner']);
  });

  for (final size in [const Size(360, 640), const Size(1024, 1366)]) {
    testWidgets(
      '홈 배너는 안전 영역과 목록을 침범하지 않고 지연 로드·갱신에도 카드가 움직이지 않는다 $size',
      (tester) async {
        await mount(tester, size: size);
        await showList(tester);
        final ad = sdk.ads.single;
        final card = find.byType(QuizCard);
        final original = tester.getRect(card);
        expect(banner(ad), findsNothing);
        ad.loaded();
        await tester.pumpAndSettle();
        final bounds = tester.getRect(banner(ad));
        expect(bounds.left, insets.left + 8);
        expect(bounds.right, size.width - insets.right - 8);
        expect(
          bounds.bottom,
          lessThanOrEqualTo(size.height - insets.bottom),
        );
        expect(bounds.width, ad.size.width.toDouble());
        expect(bounds.height, ad.size.height.toDouble());
        final viewport = tester.getRect(
          find.byType(CustomScrollView),
        );
        expect(viewport.bottom, lessThan(bounds.top));
        expect(tester.getRect(card), original);
        ad.loaded();
        await tester.pumpAndSettle();
        expect(tester.getRect(banner(ad)), bounds);
        expect(tester.getRect(card), original);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        expect(tester.getRect(card).bottom, lessThan(bounds.top));
        expect(tester.getRect(banner(ad)), bounds);
        expect(requests, ['homeBanner']);
      },
    );
  }

  testWidgets('홈 목록과 카드 보기를 전환해도 배너를 다시 요청하거나 퀴즈를 시작하지 않는다', (
    tester,
  ) async {
    await mount(tester, enabled: {home, countdown});
    await showList(tester);
    expect(requests, ['countdownBanner', 'homeBanner']);
    expect(sdk.largeRequests, [true, false]);
    final shown = sdk.ads.last;
    shown.loaded();
    await tester.pumpAndSettle();
    final bounds = tester.getRect(banner(shown));
    for (final grid in [true, false]) {
      await tester.tap(
        find.byTooltip(grid ? '카드형으로 보기' : '목록형으로 보기'),
      );
      await tester.pumpAndSettle();
      final card = find.byType(QuizCard);
      expect(tester.widget<QuizCard>(card).grid, grid);
      expect(tester.getRect(card).bottom, lessThan(bounds.top));
      expect(tester.getRect(banner(shown)), bounds);
      expect(find.byType(StartQuizDialog), findsNothing);
      expect(requests, ['countdownBanner', 'homeBanner']);
    }
  });

  testWidgets('홈 표시와 카운트다운 사전 로드는 따로 제어하고 설정 실패 시 둘 다 해제한다', (
    tester,
  ) async {
    await mount(tester, enabled: {countdown});
    await showList(tester);
    final preloaded = sdk.ads.single;
    preloaded.loaded();
    await tester.pumpAndSettle();
    expect(banner(preloaded), findsNothing);
    settings = const AsyncData({countdown, home});
    app.invalidate(monetizationSettingsProvider);
    await tester.pumpAndSettle();
    expect(requests, ['countdownBanner', 'homeBanner']);
    final shown = sdk.ads.last;
    shown.loaded();
    await tester.pumpAndSettle();
    expect(banner(shown), findsOneWidget);
    expect(banner(preloaded), findsNothing);
    settings = const AsyncData({countdown});
    app.invalidate(monetizationSettingsProvider);
    await tester.pumpAndSettle();
    expect(shown.disposals, 1);
    expect(banner(shown), findsNothing);
    expect(preloaded.disposals, 0);
    settings = AsyncError(StateError('offline'), StackTrace.current);
    app.invalidate(monetizationSettingsProvider);
    await tester.pumpAndSettle();
    expect(preloaded.disposals, 1);
    expect(requests, ['countdownBanner', 'homeBanner']);
  });

  testWidgets('배너 로드에 실패해도 퀴즈를 고를 수 있고 화면을 떠나면 재시도를 중지한다', (
    tester,
  ) async {
    await mount(tester);
    await showList(tester);
    final ad = sdk.ads.single;
    ad.fail();
    await tester.pump();
    await tester.tap(find.text('test'));
    await tester.pumpAndSettle();
    expect(find.byType(StartQuizDialog), findsOneWidget);
    expect(banner(ad), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
    expect(ad.disposals, 1);
    expect(requests, ['homeBanner']);
  });
}
