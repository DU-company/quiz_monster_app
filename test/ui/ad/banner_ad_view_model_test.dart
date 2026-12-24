import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';

class _Response extends ResponseInfo {
  _Response(String id)
    : super(responseId: id, responseExtras: const {});
}

class _Error extends LoadAdError {
  _Error() : super(3, 'test', 'private', null);
}

class _Banner extends BannerAd {
  _Banner(AdSize size, BannerAdListener listener)
    : super(
        size: size,
        listener: listener,
        adUnitId: 'test',
        request: const AdRequest(),
      );

  int loads = 0;
  int disposals = 0;
  @override
  Future<void> load() async {
    loads++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }

  void loaded() => listener.onAdLoaded!(this);
  void fail() => listener.onAdFailedToLoad!(this, _Error());
  void impression() => listener.onAdImpression!(this);
  void paid() => listener.onPaidEvent!(
    this,
    42.5,
    PrecisionType.estimated,
    'USD',
  );
}

void main() {
  const slot = (placement: AdPlacement.countdownBanner, width: 356);
  final provider = bannerAdViewModelProvider(slot);
  late ProviderContainer app;
  late ProviderSubscription<BannerAd?> subscription;
  late AsyncValue<Set<MonetizationFeature>> settings;
  late List<_Banner> ads;
  late List<Map<String, Object>> events;

  Future<void> launch(
    WidgetTester tester, {
    Future<AdSize?> Function(int)? sizeFor,
    bool enabled = true,
    bool adFree = false,
    bool throws = false,
  }) async {
    ads = [];
    events = [];
    settings = AsyncData(
      enabled ? MonetizationFeature.values.toSet() : {},
    );
    app = ProviderContainer(
      overrides: [
        interstitialAdFreeProvider.overrideWithValue(adFree),
        bannerAdSdkProvider.overrideWithValue((
          sizeFor:
              sizeFor ??
              (width) async => AdSize(width: width, height: 59),
          create: (size, listener) {
            if (throws) throw StateError('private');
            final ad = _Banner(size, listener);
            ads.add(ad);
            return ad;
          },
        )),
        monetizationSettingsProvider.overrideWith((ref) => settings),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1.1.6',
          experimentGroup: 0,
          write: (event) async => events.add(event),
        )),
      ],
    );
    addTearDown(app.dispose);
    subscription = app.listen(provider, (_, _) {});
    await tester.pump(Duration.zero);
  }

  List<Map<String, Object>> matching(AdEvent event) =>
      events.where((e) => e['event'] == event.key).toList();

  testWidgets('홈 사전 준비와 카운트다운은 한 번만 로드하고 첫 소유자만 표시한다', (
    tester,
  ) async {
    await launch(tester);
    final second = app.listen(provider, (_, _) {});
    final ad = ads.single;
    final vm = app.read(provider.notifier);
    final owner = Object();
    expect(ad.size, const AdSize(width: 356, height: 59));
    expect(vm.claim(ad, owner), isFalse);
    ad.loaded();
    expect(second.read(), same(ad));
    expect(vm.claim(ad, owner), isTrue);
    expect(vm.claim(ad, owner), isTrue);
    expect(vm.claim(ad, Object()), isFalse);
    subscription.close();
    await tester.pump(Duration.zero);
    expect(ad.disposals, 0);
    expect(ad.loads, 1);
    second.close();
    await tester.pump(Duration.zero);
    expect(ad.disposals, 1);
    ad.fail();
    ad.loaded();
    ad.impression();
    ad.paid();
    await tester.pump(const Duration(seconds: 10));
    expect(ads, hasLength(1));
    expect(events.map((e) => e['event']), [
      'ad_load_started',
      'ad_loaded',
    ]);
  });

  testWidgets('세 배치는 객체와 시도를 분리하고 갱신별 수익과 실제 노출을 연결한다', (
    tester,
  ) async {
    await launch(tester);
    for (final placement in [
      AdPlacement.homeBanner,
      AdPlacement.resultBanner,
    ]) {
      app.listen(
        bannerAdViewModelProvider((placement: placement, width: 356)),
        (_, _) {},
      );
    }
    await tester.pump(Duration.zero);
    expect(ads.toSet(), hasLength(3));
    for (final (i, ad) in ads.indexed) {
      ad.loaded();
      final placement = [
        AdPlacement.countdownBanner,
        AdPlacement.homeBanner,
        AdPlacement.resultBanner,
      ][i];
      final slotProvider = bannerAdViewModelProvider((
        placement: placement,
        width: 356,
      ));
      app.read(slotProvider.notifier).claim(ad, Object());
      ad.paid();
      ad.paid();
      ad.impression();
      ad.impression();
      ad.loaded();
      ad.impression();
      ad.paid();
    }
    final loads = matching(AdEvent.loadStarted);
    expect(loads.map((e) => e['placement']), [
      'countdownBanner',
      'homeBanner',
      'resultBanner',
    ]);
    expect(loads.map((e) => e['attempt_id']).toSet(), hasLength(3));
    final impressions = matching(AdEvent.impression);
    final payments = matching(AdEvent.paid);
    expect(impressions, hasLength(6));
    expect(payments, hasLength(6));
    for (var i = 0; i < payments.length; i++) {
      final paid = payments[i];
      expect(paid['value_micros'], 42.5);
      expect(paid['currency_code'], 'USD');
      expect(paid['precision'], 'estimated');
      expect(paid['impression_id'], i % 2 + 1);
      for (final field in [
        'attempt_id',
        'impression_id',
        'placement',
      ]) {
        expect(paid[field], impressions[i][field]);
      }
    }
  });

  testWidgets('같은 응답을 다시 전달해도 실제 노출과 수익을 중복 기록하지 않는다', (
    tester,
  ) async {
    await launch(tester);
    final ad = ads.single;
    final owner = Object();
    for (final id in ['a', 'a', 'b']) {
      ad.responseInfo = _Response(id);
      ad.loaded();
      app.read(provider.notifier).claim(ad, owner);
      ad.impression();
      ad.paid();
    }
    expect(matching(AdEvent.impression), hasLength(2));
    expect(matching(AdEvent.paid), hasLength(2));
  });

  testWidgets('최초 실패와 재로드 실패는 1·2·4초 뒤 재시도하고 이전 콜백을 무시한다', (
    tester,
  ) async {
    await launch(tester);
    final first = ads.single;
    first.fail();
    first.fail();
    first.loaded();
    await tester.pump(const Duration(milliseconds: 999));
    expect(ads, hasLength(1));
    await tester.pump(const Duration(milliseconds: 1));
    final next = ads.last;
    next.loaded();
    first.fail();
    expect(subscription.read(), same(next));
    for (final delay in [1, 2, 4]) {
      final count = ads.length;
      ads.last.fail();
      expect(subscription.read(), isNull);
      await tester.pump(Duration(milliseconds: delay * 1000 - 1));
      expect(ads, hasLength(count));
      await tester.pump(const Duration(milliseconds: 1));
      expect(ads, hasLength(count + 1));
    }
    ads.last.fail();
    await tester.pump(const Duration(seconds: 30));
    expect(ads, hasLength(5));
    expect(ads.map((ad) => ad.disposals), everyElement(1));
    expect(
      matching(AdEvent.loadFailed).map((e) => e['error_code']),
      everyElement(3),
    );
  });

  testWidgets('설정 미확인과 비활성화 시 미완료 객체를 폐기하고 예약한 재시도를 중지한다', (
    tester,
  ) async {
    await launch(tester, enabled: false);
    expect(ads, isEmpty);
    Future<void> change(
      AsyncValue<Set<MonetizationFeature>> value,
    ) async {
      settings = value;
      app.invalidate(monetizationSettingsProvider);
      await tester.pump(Duration.zero);
    }

    const allowed = AsyncData({MonetizationFeature.countdownBanner});
    await change(allowed);
    final stale = ads.single;
    await change(const AsyncLoading());
    expect(stale.disposals, 1);
    stale.loaded();
    expect(subscription.read(), isNull);
    await change(allowed);
    ads.last.fail();
    await change(const AsyncData({}));
    await tester.pump(const Duration(seconds: 10));
    expect(ads, hasLength(2));
    expect(matching(AdEvent.loaded), isEmpty);
  });

  testWidgets('화면 이탈 후 완료된 크기 조회로 새 광고를 만들지 않는다', (tester) async {
    final pending = Completer<AdSize?>();
    await launch(tester, sizeFor: (_) => pending.future);
    subscription.close();
    await tester.pump(Duration.zero);
    pending.complete(AdSize.banner);
    await tester.pump(Duration.zero);
    expect(ads, isEmpty);
    expect(events, isEmpty);
  });

  testWidgets('광고 제거 권한이 있으면 사전 요청을 시작하지 않는다', (tester) async {
    await launch(tester, adFree: true);
    expect(ads, isEmpty);
    expect(events, isEmpty);
  });

  testWidgets('가용 너비보다 큰 SDK 응답은 생략한다', (tester) async {
    await launch(
      tester,
      sizeFor: (width) async => AdSize(width: width + 1, height: 52),
    );
    expect(ads, isEmpty);
    expect(events, isEmpty);
  });

  testWidgets('생성 예외는 코드만 기록하며 구독 해제 직후 예약된 재시도를 취소한다', (
    tester,
  ) async {
    await launch(tester, throws: true);
    subscription.close();
    await tester.pump(const Duration(seconds: 10));
    expect(matching(AdEvent.loadStarted), hasLength(1));
    expect(matching(AdEvent.loadFailed).single['error_code'], -1);
    expect(events.toString(), isNot(contains('private')));
  });
}
