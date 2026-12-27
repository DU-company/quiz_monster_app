import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/router/router_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_detail_entity.dart';
import 'package:quiz_monster/data/models/pagination_params.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/timer_widget.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;
import 'fake_banner.dart';

class _Home extends QuizViewModel {
  @override
  PaginationState build() => PaginationSuccess(items: [quiz(1)]);
}

class _Questions extends Fake implements QuizDataSource {
  final levels = <int?>[];

  @override
  Future<List<QuizDetailEntity>> fetchQuizDetails(
    PaginationParams params,
  ) async {
    levels.add(params.p_level);
    return [
      QuizDetailEntity(
        id: '${levels.length}',
        level: 2,
        imgUrl: null,
        question: '${levels.length}판 질문',
        answer: '답',
      ),
    ];
  }
}

class _Interstitial extends Fake implements InterstitialAd {
  @override
  FullScreenContentCallback<InterstitialAd>?
  fullScreenContentCallback;
  @override
  OnPaidEventCallback? onPaidEvent;
  int shows = 0;

  @override
  Future<void> show() async => shows++;

  @override
  Future<void> dispose() async {}
}

void main() {
  for (final off in [...MonetizationFeature.values, null]) {
    final scenario = off == null ? '설정 조회 예외' : '${off.name} 중단';
    testWidgets('$scenario 시 허용된 광고만 요청하고 같은 설정으로 무료 재시작한다', (
      tester,
    ) async {
      final fonts = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/Roboto-Medium.ttf'));
      await fonts.load();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(480, 920);
      addTearDown(tester.view.reset);
      tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      // 이전 버전의 최근 노출 시각은 무시하고 저장된 1회와 이번 두 판만 센다.
      SharedPreferences.setMockInitialValues({
        'startInterstitial.frequency.v1':
            '{"starts":1,"impressionUs":${DateTime.now().microsecondsSinceEpoch}}',
      });
      final enabled = off == null
          ? <MonetizationFeature>{}
          : (MonetizationFeature.values.toSet()..remove(off));
      final showAd = enabled.contains(
        MonetizationFeature.interstitial,
      );
      final banners = FakeBannerSdk();
      final ads = <_Interstitial>[];
      final questions = _Questions();
      final starts = FakeStatisticsSource();
      final events = <Map<String, Object>>[];
      final app = ProviderContainer(
        overrides: [
          monetizationSettingsProvider.overrideWith((_) {
            if (off == null) throw StateError('offline');
            return AsyncData(enabled);
          }),
          quizViewModelProvider.overrideWith(_Home.new),
          quizDataSourceProvider.overrideWithValue(questions),
          quizStatisticsDataSourceProvider.overrideWithValue(starts),
          bannerAdSdkProvider.overrideWithValue(banners.sdk),
          bannerWidgetBuilderProvider.overrideWithValue(
            banners.widget,
          ),
          interstitialAdLoaderProvider.overrideWithValue(() async {
            final ad = _Interstitial();
            ads.add(ad);
            return ad;
          }),
          countdownBeepProvider.overrideWithValue((
            play: (_) {},
            stop: () {},
          )),
          warningSoundProvider.overrideWithValue((
            play: (_) {},
            stop: () {},
          )),
          measurementSessionProvider.overrideWithValue((
            sessionId: 1,
            platform: TargetPlatform.android,
            appVersion: '1',
            experimentGroup: 0,
            write: (event) async => events.add(event),
          )),
        ],
      );
      final router = app.read(goRouterProvider);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: app,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      var loaded = 0;
      Future<void> checkBanner(MonetizationFeature feature) async {
        for (final ad in banners.ads.skip(loaded)) {
          expect(ad.loads, 1);
          ad.loaded();
        }
        loaded = banners.ads.length;
        await tester.pump();
        final visible = banners.ads.where(
          (ad) => find.byKey(ObjectKey(ad)).evaluate().isNotEmpty,
        );
        expect(visible, hasLength(enabled.contains(feature) ? 1 : 0));
        if (visible.isNotEmpty) visible.single.impression();
      }

      Future<void> play(int number) async {
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(TimeCountScreen), findsOneWidget);
        await checkBanner(MonetizationFeature.countdownBanner);
        await tester.pump(const Duration(seconds: 5));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('$number판 질문'), findsOneWidget);
        expect(
          tester
              .widget<TimerWidget>(find.byType(TimerWidget))
              .remainingSeconds,
          12,
        );
      }

      await checkBanner(MonetizationFeature.homeBanner);
      for (final target in [
        find.text('test'),
        find.text('게임 설정하기'),
        find.text('보통'),
        find.text('다음'),
      ]) {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      app
          .read(timeViewModelProvider.notifier)
          .onTimeChanged(const Duration(seconds: 12));
      await tester.tap(find.text('시작하기'));
      await play(1);
      await tester.tap(find.text('정답 보기'));
      await tester.pump();
      await tester.tap(find.text('마치기'));
      await tester.pumpAndSettle();
      await checkBanner(MonetizationFeature.resultBanner);
      expect(ads.every((ad) => ad.shows == 0), isTrue);

      await tester.tap(find.text('다시 한 판'));
      await tester.tap(find.text('다시 한 판'));
      if (showAd) {
        final shown = ads.singleWhere((ad) => ad.shows == 1);
        final callback = shown.fullScreenContentCallback!;
        callback.onAdImpression!(shown);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.byType(TimeCountScreen), findsNothing);
        callback.onAdDismissedFullScreenContent!(shown);
        callback.onAdDismissedFullScreenContent!(shown);
      }
      await play(2);
      expect(questions.levels, [2, 2]);
      expect(starts.ids, [1, 1]);
      for (final event in [
        GameEvent.startConfirmed,
        GameEvent.playable,
      ]) {
        expect(
          events
              .where((e) => e['event'] == event.key)
              .map((e) => e['round_id']),
          [1, 2],
        );
      }
      expect(
        events
            .where((e) => e['event'] == 'replay_started')
            .single['source_round_id'],
        1,
      );
      final requests = events
          .where((e) => e['event'] == 'ad_load_started')
          .map((e) => e['placement']);
      expect(requests.length, banners.ads.length + ads.length);
      expect(requests.toSet(), {
        // 퀴즈만 진행한 경우 미니게임 배너는 활성 상태여도 요청하지 않는다.
        if (enabled.contains(MonetizationFeature.homeBanner))
          'homeBanner',
        if (enabled.contains(MonetizationFeature.countdownBanner))
          'countdownBanner',
        if (enabled.contains(MonetizationFeature.resultBanner))
          'resultBanner',
        if (showAd) 'startInterstitial',
      });
      expect(
        events
            .where((e) => e['event'] == 'ad_impression')
            .map((e) => e['placement']),
        [
          if (enabled.contains(MonetizationFeature.homeBanner))
            'homeBanner',
          if (enabled.contains(MonetizationFeature.countdownBanner))
            'countdownBanner',
          if (enabled.contains(MonetizationFeature.resultBanner))
            'resultBanner',
          if (showAd) 'startInterstitial',
          if (enabled.contains(MonetizationFeature.countdownBanner))
            'countdownBanner',
        ],
      );
      await tester.pumpWidget(const SizedBox.shrink());
      // Flutter의 타이머 누수 검사 전에 두 번째 판의 Provider를 해제한다.
      app.dispose();
    });
  }
}
