import 'dart:async';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_banner.dart';

class _Response extends ResponseInfo {
  _Response(String id)
    : super(responseId: id, responseExtras: const {});
}

void main() {
  const slot = (
    placement: AdPlacement.countdownBanner,
    width: 356,
    maxHeight: 150,
    roundId: null,
  );
  final provider = bannerAdViewModelProvider(slot);
  late ProviderContainer app;
  late ProviderSubscription<BannerAd?> subscription;
  late AsyncValue<Set<MonetizationFeature>> settings;
  late List<FakeBanner> ads;
  late List<Map<String, Object>> events;

  Future<void> launch(
    WidgetTester tester, {
    Future<AdSize?> Function(int)? sizeFor,
    Future<AdSize?> Function(int)? largeSizeFor,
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
          sizeFor: (width, {required large}) async {
            if (large && largeSizeFor != null) {
              return largeSizeFor(width);
            }
            if (sizeFor != null) return sizeFor(width);
            return AdSize(width: width, height: 59);
          },
          create: (size, listener) {
            if (throws) throw StateError('private');
            final ad = FakeBanner(size, listener);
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
        bannerAdViewModelProvider((
          placement: placement,
          width: 356,
          maxHeight: 150,
          roundId: placement == AdPlacement.resultBanner ? 9 : null,
        )),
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
        maxHeight: 150,
        roundId: placement == AdPlacement.resultBanner ? 9 : null,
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
    for (final event in events) {
      expect(
        event['round_id'],
        event['placement'] == 'resultBanner' ? 9 : null,
      );
    }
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

  testWidgets('홈·결과 배너 갱신은 전면 광고의 유효 시작 횟수를 변경하지 않는다', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await launch(tester);
    final counter = app.read(adCountProvider.notifier);
    await tester.pump();
    for (var id = 1; id <= 3; id++) {
      counter.recordStart(id);
    }
    counter.recordImpression(3);
    expect(app.read(adCountProvider), 0);
    counter.recordStart(4);
    for (final placement in [
      AdPlacement.homeBanner,
      AdPlacement.resultBanner,
    ]) {
      final banner = bannerAdViewModelProvider((
        placement: placement,
        width: 356,
        maxHeight: 150,
        roundId: placement == AdPlacement.homeBanner ? null : 4,
      ));
      app.listen(banner, (_, _) {});
      await tester.pump();
      final ad = ads.last..loaded();
      expect(app.read(banner.notifier).claim(ad, Object()), isTrue);
      ad
        ..impression()
        ..paid()
        ..loaded()
        ..impression()
        ..paid();
    }
    expect(matching(AdEvent.impression), hasLength(4));
    expect(app.read(adCountProvider), 1);
    expect(counter.recordStart(5), AdSkipReason.count);
    expect(counter.recordStart(6), isNull);
  });

  testWidgets('같은 너비로 결과가 빠르게 바뀌면 이전 판의 늦은 콜백을 무시한다', (tester) async {
    await launch(tester);
    final previous = bannerAdViewModelProvider((
      placement: AdPlacement.resultBanner,
      width: 356,
      maxHeight: 150,
      roundId: 1,
    ));
    final current = bannerAdViewModelProvider((
      placement: AdPlacement.resultBanner,
      width: 356,
      maxHeight: 150,
      roundId: 2,
    ));
    final watcher = app.listen(previous, (_, _) {});
    await tester.pump();
    final stale = ads.last;
    watcher.close();
    app.listen(current, (_, _) {});
    await tester.pump(Duration.zero);
    final next = ads.last;
    expect(next, isNot(same(stale)));
    expect(stale.disposals, 1);
    stale
      ..loaded()
      ..impression()
      ..paid()
      ..fail();
    next.loaded();
    expect(app.read(current.notifier).claim(next, Object()), isTrue);
    next.impression();
    await tester.pump(const Duration(seconds: 10));
    expect(ads, hasLength(3));
    expect(matching(AdEvent.loaded).single['round_id'], 2);
    expect(matching(AdEvent.impression).single['round_id'], 2);
    expect(matching(AdEvent.paid), isEmpty);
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

  for (final reason in ['미지원', '크기 없음', '너비 초과', '높이 초과']) {
    testWidgets('대형 배너 $reason 시 표준 배너 한 건만 요청한다', (tester) async {
      final attempts = <String>[];
      await launch(
        tester,
        largeSizeFor: (width) async {
          attempts.add('large');
          return switch (reason) {
            '미지원' => throw MissingPluginException(),
            '크기 없음' => null,
            '너비 초과' => AdSize(width: width + 1, height: 90),
            _ => AdSize(width: width, height: 151),
          };
        },
        sizeFor: (width) async {
          attempts.add('standard');
          return AdSize(width: width, height: 55);
        },
      );
      expect(attempts, ['large', 'standard']);
      expect(ads.single.size.height, 55);
      expect(matching(AdEvent.loadStarted), hasLength(1));
      ads.single.loaded();
      expect(subscription.read(), same(ads.single));
    });
  }

  testWidgets('대형 배너 로드 실패 시 1초 뒤 표준 크기로만 다시 요청한다', (tester) async {
    await launch(
      tester,
      largeSizeFor: (width) async =>
          AdSize(width: width, height: 120),
    );
    expect(ads.single.size.height, 120);
    ads.single.fail();
    await tester.pump(const Duration(milliseconds: 999));
    expect(ads, hasLength(1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(ads, hasLength(2));
    expect(ads.last.size.height, 59);
    ads.last.loaded();
    expect(subscription.read(), same(ads.last));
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
