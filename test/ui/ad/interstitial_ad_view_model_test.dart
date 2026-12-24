import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ShowError extends AdError {
  _ShowError() : super(7, 'test', 'private');
}

class _Ad extends Fake implements InterstitialAd {
  @override
  FullScreenContentCallback<InterstitialAd>?
  fullScreenContentCallback;
  @override
  OnPaidEventCallback? onPaidEvent;
  int shows = 0;
  int disposals = 0;
  Future<void> Function()? present;

  @override
  Future<void> show() {
    shows++;
    return present?.call() ?? Future.value();
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }

  void impression() =>
      fullScreenContentCallback!.onAdImpression!(this);
  void dismiss() =>
      fullScreenContentCallback!.onAdDismissedFullScreenContent!(
        this,
      );
  void fail() =>
      fullScreenContentCallback!.onAdFailedToShowFullScreenContent!(
        this,
        _ShowError(),
      );
  void paid() =>
      onPaidEvent!(this, 42.5, PrecisionType.estimated, 'USD');
}

void main() {
  late ProviderContainer app;
  late InterstitialAdViewModel vm;
  late List<int> continued;
  late List<Map<String, Object>> events;
  late ProviderSubscription<InterstitialStatus> subscription;
  late AsyncValue<Set<MonetizationFeature>> settings;

  Future<void> launch(
    WidgetTester tester,
    InterstitialAdLoader loader, {
    bool adFree = false,
  }) async {
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    SharedPreferences.setMockInitialValues({});
    continued = [];
    events = [];
    settings = const AsyncData({MonetizationFeature.interstitial});
    app = ProviderContainer(
      overrides: [
        interstitialAdLoaderProvider.overrideWithValue(loader),
        interstitialAdFreeProvider.overrideWithValue(adFree),
        monetizationSettingsProvider.overrideWith((ref) => settings),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1.1.6',
          experimentGroup: 0,
          write: (e) async => events.add(e),
        )),
      ],
    );
    addTearDown(app.dispose);
    app.read(adCountProvider);
    subscription = app.listen(
      interstitialAdViewModelProvider,
      (_, _) {},
    );
    vm = app.read(interstitialAdViewModelProvider.notifier);
    await tester.pump();
  }

  void start(int id) => vm.showBeforeStart(
    roundId: id,
    onContinue: () => continued.add(id),
  );

  List<Map<String, Object>> matching(AdEvent event) =>
      events.where((e) => e['event'] == event.key).toList();

  testWidgets('준비된 광고도 첫 판과 두 번째 판을 건너뛰고 세 번째 판을 닫은 후 한 번만 진행한다', (
    tester,
  ) async {
    final ad = _Ad();
    var requests = 0;
    await launch(tester, () async => ++requests == 1 ? ad : _Ad());
    start(1);
    start(2);
    expect(matching(AdEvent.opportunity), isEmpty);
    start(3);
    start(3);
    expect(continued, [1, 2]);
    expect(ad.shows, 1);
    expect(requests, 1);
    expect(app.read(adCountProvider), 3);
    expect(
      matching(AdEvent.opportunity).single['placement'],
      'startInterstitial',
    );
    ad.paid();
    ad.paid();
    expect(app.read(adCountProvider), 3);
    ad.impression();
    ad.impression();
    expect(app.read(adCountProvider), 0);
    expect(continued, [1, 2]);
    ad.dismiss();
    ad.fail();
    ad.dismiss();
    await tester.pump();
    expect(continued, [1, 2, 3]);
    expect(ad.disposals, 1);
    expect(requests, 2);
    expect(matching(AdEvent.showFailed), isEmpty);
    final paid = matching(AdEvent.paid).single;
    expect(paid['value_micros'], 42.5);
    expect(
      paid['impression_id'],
      matching(AdEvent.impression).single['impression_id'],
    );
    expect(
      paid['attempt_id'],
      matching(AdEvent.opportunity).single['attempt_id'],
    );
    start(4);
    ad.impression();
    expect(app.read(adCountProvider), 1);
  });

  testWidgets('시간을 진행하지 않아도 유효한 시작 3·6·9회에만 전면 광고를 표시한다', (
    tester,
  ) async {
    final ads = <_Ad>[];
    await launch(tester, () async {
      final ad = _Ad();
      ads.add(ad);
      return ad;
    });
    for (var id = 1; id <= 9; id++) {
      final ad = ads.last;
      start(id);
      start(id);
      expect(ad.shows, id % 3 == 0 ? 1 : 0);
      if (id % 3 == 0) {
        ad.impression();
        ad.dismiss();
        await tester.pump();
      }
      expect(app.read(adCountProvider), id % 3);
    }
    expect(continued, [1, 2, 3, 4, 5, 6, 7, 8, 9]);
    expect(matching(AdEvent.impression).map((e) => e['round_id']), [
      3,
      6,
      9,
    ]);
  });

  testWidgets('세 번째 판에 로딩 중이면 바로 진행하고 늦은 성공은 다음 판에서만 사용한다', (
    tester,
  ) async {
    final pending = Completer<InterstitialAd>();
    final ad = _Ad();
    var requests = 0;
    await launch(
      tester,
      () => ++requests == 1 ? pending.future : Future.value(_Ad()),
    );
    start(1);
    start(2);
    start(3);
    expect(continued, [1, 2, 3]);
    expect(matching(AdEvent.opportunity), hasLength(1));
    expect(matching(AdEvent.skipped).last['skip_reason'], 'notReady');
    pending.complete(ad);
    await tester.pump();
    expect(requests, 1);
    expect(ad.shows, 0);
    start(4);
    expect(ad.shows, 1);
    ad.dismiss();
    expect(app.read(adCountProvider), 4);
    start(5);
    ad.impression();
    expect(app.read(adCountProvider), 1);
    expect(continued, [1, 2, 3, 4, 5]);
    await tester.pump();
  });

  for (final failure in ['callback', 'sync', 'async']) {
    testWidgets('표시 실패 $failure 후 누적 횟수를 보존하고 다음 기회를 미리 준비한다', (
      tester,
    ) async {
      final ad = _Ad();
      final next = _Ad();
      if (failure == 'sync') {
        ad.present = () => throw StateError('sync');
      }
      if (failure == 'async') {
        ad.present = () => Future.error(StateError('async'));
      }
      var count = 0;
      await launch(tester, () async => ++count == 1 ? ad : next);
      start(1);
      start(2);
      start(3);
      if (failure == 'callback') ad.fail();
      await tester.pump();
      ad.dismiss();
      ad.impression();
      expect(continued, [1, 2, 3]);
      expect(ad.disposals, 1);
      expect(app.read(adCountProvider), 3);
      expect(
        matching(AdEvent.showFailed).single['error_code'],
        failure == 'callback' ? 7 : -1,
      );
      start(4);
      ad.fail();
      expect(next.shows, 1);
      expect(continued, [1, 2, 3]);
      next.dismiss();
      expect(continued, [1, 2, 3, 4]);
      await tester.pump();
    });
  }

  testWidgets('최초 로드와 재로드 실패 시 대기를 늘리고 재시도를 제한한다', (tester) async {
    var requests = 0;
    final ad = _Ad();
    await launch(tester, () async {
      requests++;
      if (requests == 2) return ad;
      throw StateError('no fill');
    });
    start(1);
    start(2);
    start(3);
    expect(continued, [1, 2, 3]);
    await tester.pump(const Duration(milliseconds: 999));
    expect(requests, 1);
    await tester.pump(const Duration(milliseconds: 1));
    start(4);
    expect(ad.shows, 1);
    ad.dismiss();
    await tester.pump();
    expect(requests, 3);
    for (final seconds in [1, 2, 4]) {
      await tester.pump(Duration(seconds: seconds));
    }
    await tester.pump(const Duration(minutes: 1));
    expect(requests, 6);
    expect(matching(AdEvent.loadFailed), hasLength(5));
    expect(
      app.read(interstitialAdViewModelProvider),
      InterstitialStatus.failed,
    );
  });

  testWidgets('설정 갱신 중에는 이전 요청을 버리고 복구 후 한 개만 다시 준비한다', (
    tester,
  ) async {
    final pending = Completer<InterstitialAd>();
    final stale = _Ad();
    final ready = _Ad();
    var requests = 0;
    await launch(
      tester,
      () => ++requests == 1 ? pending.future : Future.value(ready),
    );
    settings = const AsyncLoading();
    app.invalidate(monetizationSettingsProvider);
    // 설정이 바뀐 직후 Riverpod이 다음 갱신을 처리하기 전에 로드가 끝난다.
    pending.complete(stale);
    await tester.pump(Duration.zero);
    expect(stale.disposals, 1);
    start(1);
    start(2);
    start(3);
    expect(matching(AdEvent.skipped).last['skip_reason'], 'disabled');
    expect(continued, [1, 2, 3]);
    settings = const AsyncData({MonetizationFeature.interstitial});
    app.invalidate(monetizationSettingsProvider);
    await tester.pump(Duration.zero);
    expect(requests, 2);
    settings = const AsyncData({});
    app.invalidate(monetizationSettingsProvider);
    await tester.pump(Duration.zero);
    expect(ready.disposals, 1);
    expect(ready.shows, 0);
  });

  testWidgets('마지막 화면이 사라지면 재시도를 중지하고 늦은 로드를 해제한다', (tester) async {
    var requests = 0;
    final pending = Completer<InterstitialAd>();
    await launch(
      tester,
      () => ++requests == 1
          ? Future.error(StateError('failed'))
          : pending.future,
    );
    subscription.close();
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(requests, 1);
    final resumed = app.listen(
      interstitialAdViewModelProvider,
      (_, _) {},
    );
    await tester.pump();
    expect(requests, 2);
    resumed.close();
    await tester.pump();
    final lateAd = _Ad();
    pending.complete(lateAd);
    await tester.pump();
    expect(lateAd.disposals, 1);
    expect(lateAd.shows, 0);
  });

  testWidgets('앱 비활성 시 생략하고 복귀로 표시하지 않는다', (tester) async {
    final ad = _Ad();
    await launch(tester, () async => ad);
    start(1);
    start(2);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.inactive,
    );
    start(3);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await tester.pump();
    expect(ad.shows, 0);
    expect(matching(AdEvent.skipped).last['skip_reason'], 'inactive');
    expect(continued, [1, 2, 3]);
    start(4);
    expect(ad.shows, 1);
  });

  testWidgets('광고 제거 권한은 요청과 표시를 모두 차단한다', (tester) async {
    await launch(tester, () => fail('광고 요청 금지'), adFree: true);
    start(1);
    start(2);
    start(3);
    expect(matching(AdEvent.loadStarted), isEmpty);
    expect(matching(AdEvent.skipped).last['skip_reason'], 'adFree');
    expect(continued, [1, 2, 3]);
  });
}
