import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/service/ad_service.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';

typedef BannerAdSdk = ({
  Future<AdSize?> Function(int width, {required bool large}) sizeFor,
  BannerAd Function(AdSize size, BannerAdListener listener) create,
});

final bannerAdSdkProvider = Provider<BannerAdSdk?>((ref) {
  if (!Platform.isIOS && !Platform.isAndroid) return null;
  return (
    sizeFor: (width, {required large}) => large
        ? AdSize.getLargeAnchoredAdaptiveBannerAdSize(width)
        // 홈과 미니게임은 표준 적응형 크기를 사용한다.
        // ignore: deprecated_member_use
        : AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
            width,
          ),
    create: (size, listener) => BannerAd(
      size: size,
      adUnitId: AdMobService.bannerAdUnitId,
      listener: listener,
      request: const AdRequest(),
    ),
  );
});

// 배치 허용 여부를 화면의 공간 확보와 실제 요청에 동일하게 적용한다.
final enabledBannerSdkProvider = Provider.autoDispose
    .family<BannerAdSdk?, AdPlacement>((ref, placement) {
      final feature = switch (placement) {
        AdPlacement.countdownBanner =>
          MonetizationFeature.countdownBanner,
        AdPlacement.homeBanner => MonetizationFeature.homeBanner,
        AdPlacement.resultBanner => MonetizationFeature.resultBanner,
        AdPlacement.miniGameBanner =>
          MonetizationFeature.miniGameBanner,
        AdPlacement.startInterstitial => null,
      };
      if (feature == null ||
          ref.watch(interstitialAdFreeProvider) ||
          !ref.watch(monetizationEnabledProvider(feature))) {
        return null;
      }
      return ref.watch(bannerAdSdkProvider);
    });

// 결과 배너는 판마다 구분하고 카운트다운은 홈 사전 로드와 공유한다.
typedef BannerSlot = ({
  AdPlacement placement,
  int width,
  int maxHeight,
  int? roundId,
});

final bannerAdViewModelProvider = NotifierProvider.autoDispose.family(
  BannerAdViewModel.new,
);

// 전환 중 같은 크기의 미니게임 두 화면이 겹쳐도 로드 중인 광고까지 진입별로 분리한다.
final miniGameBannerAdViewModelProvider = NotifierProvider.autoDispose
    .family(
      ((BannerSlot, Object) visit) => BannerAdViewModel(visit.$1),
    );

class BannerAdViewModel extends Notifier<BannerAd?> {
  BannerAdViewModel(this.slot);

  final BannerSlot slot;
  static const _retrySeconds = [1, 2, 4];
  int _retries = 0;
  int _generation = 0;
  bool _paused = false;
  Timer? _retry;
  BannerAd? _ad;
  Object? _owner;
  int? _roundId;

  @override
  BannerAd? build() {
    if (slot.width <= 0 ||
        (slot.placement == AdPlacement.resultBanner &&
            slot.roundId == null)) {
      return null;
    }
    final sdk = ref.watch(enabledBannerSdkProvider(slot.placement));
    if (sdk == null) return null;

    _paused = false;
    ref.onCancel(() {
      _paused = true;
      _retry?.cancel();
    });
    ref.onResume(() {
      _paused = false;
      if (_retry != null) _scheduleRetry(sdk);
    });
    ref.onDispose(() {
      _retry?.cancel();
      _retry = null;
      _retries = 0;
      _discard();
    });
    unawaited(_load(sdk));
    return null;
  }

  // 홈 사전 로드와 별개로 실제 표시 위젯 하나만 객체를 소유한다.
  bool claim(BannerAd ad, Object owner) {
    if (!identical(ad, state)) return false;
    if (_owner == null &&
        slot.placement == AdPlacement.countdownBanner) {
      _roundId = ref.read(quizRoundProvider)?.id;
    }
    _owner ??= owner;
    return identical(_owner, owner);
  }

  // 홈이 라우트 아래 남아 있어도 이미 붙였던 광고는 다음 판에 쓰지 않는다.
  void release(Object owner) {
    scheduleMicrotask(() {
      if (identical(_owner, owner)) ref.invalidateSelf();
    });
  }

  void _discard() {
    _generation++;
    _owner = null;
    _roundId = null;
    final ad = _ad;
    _ad = null;
    if (ad != null) unawaited(_disposeAd(ad));
  }

  Future<void> _disposeAd(BannerAd ad) async {
    try {
      await ad.dispose();
    } catch (_) {
      // SDK 정리 오류는 화면 이동과 분리한다.
    }
  }

  void _scheduleRetry(BannerAdSdk sdk) {
    if (_retries >= _retrySeconds.length) return;
    _retry = Timer(Duration(seconds: _retrySeconds[_retries]), () {
      _retry = null;
      _retries++;
      unawaited(_load(sdk));
    });
    if (_paused) _retry!.cancel();
  }

  Future<void> _load(BannerAdSdk sdk) async {
    final generation = ++_generation;
    bool active() => generation == _generation && ref.mounted;
    // 대형 크기 조회가 불가능하거나 지면을 벗어나면 광고 요청 전에 표준 크기를 확인한다.
    // 실제 로드 실패는 기존 재시도 간격을 지키며 다음 시도부터 표준 배너로 복구한다.
    Future<AdSize?> resolveSize({required bool large}) async {
      try {
        final size = await sdk.sizeFor(slot.width, large: large);
        if (size != null &&
            size.width > 0 &&
            size.width <= slot.width &&
            size.height > 0 &&
            size.height <= slot.maxHeight) {
          return size;
        }
      } catch (_) {
        // 이전 네이티브 플러그인은 대형 배너 API를 제공하지 않을 수 있다.
      }
      return null;
    }

    final preferLarge =
        _retries == 0 &&
        (slot.placement == AdPlacement.countdownBanner ||
            slot.placement == AdPlacement.resultBanner);
    AdSize? size;
    if (preferLarge) {
      size = await resolveSize(large: true);
      if (!active()) return;
    }
    size ??= await resolveSize(large: false);
    if (!active() || size == null) return;

    final attemptId = nextAdAttemptId();
    var impressionId = 0;
    String? responseId;

    // 통계 전송 시 같은 SDK 객체의 갱신은 새 노출로 구분한다.
    void record(AdEvent event, {int? errorCode, AdRevenue? revenue}) {
      if (event == AdEvent.impression || event == AdEvent.paid) {
        if (!active() || impressionId == 0 || _owner == null) return;
      }
      // 통계 전송 시 수익 원본 단위와 실제 노출을 별도로 기록한다.
      ref
          .read(monetizationRecorderProvider)
          .ad(
            event,
            placement: slot.placement,
            attemptId: attemptId,
            impressionId: impressionId,
            roundId: slot.roundId ?? _roundId,
            errorCode: errorCode,
            revenue: revenue,
          );
    }

    void fail(Object error) {
      if (!active()) return;
      // 오류 원문은 통계에 남기지 않는다.
      record(
        AdEvent.loadFailed,
        errorCode: error is AdError ? error.code : -1,
      );
      _discard();
      state = null;
      _scheduleRetry(sdk);
    }

    // 크기 계산만으로 광고 요청을 집계하지 않는다.
    record(AdEvent.loadStarted);
    try {
      final ad = sdk.create(
        size,
        BannerAdListener(
          onAdLoaded: (ad) {
            if (!active()) return;
            final id = ad.responseInfo?.responseId;
            if (id != null && id == responseId) return;
            responseId = id;
            impressionId++;
            if (impressionId > 1) return;
            _retries = 0;
            // 로드 성공은 노출로 집계하지 않는다.
            record(AdEvent.loaded);
            state = _ad;
          },
          onAdFailedToLoad: (_, error) => fail(error),
          // SDK 노출과 수익의 콜백 순서와 무관하게 동일한 ID를 사용한다.
          onAdImpression: (_) => record(AdEvent.impression),
          onPaidEvent: (_, amount, precision, currency) {
            // 수익 통계에 SDK 금액·정밀도·통화를 그대로 보존한다.
            record(
              AdEvent.paid,
              revenue: (
                valueMicros: amount,
                precision: precision,
                currencyCode: currency,
              ),
            );
          },
        ),
      );
      _ad = ad;
      await ad.load();
    } catch (error) {
      fail(error);
    }
  }
}
