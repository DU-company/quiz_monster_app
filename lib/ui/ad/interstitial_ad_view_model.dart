import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/service/ad_service.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';

typedef InterstitialAdLoader = Future<InterstitialAd> Function();

final interstitialAdLoaderProvider = Provider<InterstitialAdLoader?>(
  (ref) => Platform.isIOS || Platform.isAndroid ? _loadAd : null,
);

Future<InterstitialAd> _loadAd() {
  final result = Completer<InterstitialAd>();
  void fail(Object error) {
    if (!result.isCompleted) result.completeError(error);
  }

  unawaited(
    InterstitialAd.load(
      adUnitId: AdMobService.interstitialAdId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (!result.isCompleted) result.complete(ad);
        },
        onAdFailedToLoad: fail,
      ),
    ).catchError(fail),
  );
  return result.future;
}

Future<void> _dispose(InterstitialAd ad) async {
  try {
    await ad.dispose();
  } catch (_) {
    // SDK 정리 실패가 다음 판을 막지 않도록 한다.
  }
}

final interstitialAdFreeProvider = Provider<bool>((ref) => false);

final _blockedReason = Provider<AdSkipReason?>((ref) {
  if (!ref.watch(
        monetizationEnabledProvider(MonetizationFeature.interstitial),
      ) ||
      ref.watch(interstitialAdLoaderProvider) == null) {
    return AdSkipReason.disabled;
  }
  return ref.watch(interstitialAdFreeProvider)
      ? AdSkipReason.adFree
      : null;
});

enum InterstitialStatus { idle, loading, ready, showing, failed }

final interstitialAdViewModelProvider = NotifierProvider(
  InterstitialAdViewModel.new,
);

class InterstitialAdViewModel extends Notifier<InterstitialStatus> {
  static const _retrySeconds = [1, 2, 4];
  int _retries = 0;
  Timer? _retry;
  int _epoch = 0;
  int _lastRound = 0;
  bool _paused = false;
  bool _loading = false;
  ({int id, InterstitialAd ad})? _ready;
  InterstitialAd? _showing;

  @override
  InterstitialStatus build() {
    ref.listen(_blockedReason, (_, reason) {
      if (reason != null) {
        _stopPreload();
        if (_showing == null) state = InterstitialStatus.idle;
      } else {
        scheduleMicrotask(_preload);
      }
    });
    ref.onCancel(() {
      _paused = true;
      // 경로 전환 중 같은 프레임에 다시 구독하면 준비된 광고를 유지한다.
      scheduleMicrotask(() {
        if (_paused && ref.mounted) _stopPreload();
      });
    });
    ref.onResume(() {
      _paused = false;
      scheduleMicrotask(_preload);
    });
    ref.onDispose(() {
      _stopPreload();
      final showing = _showing;
      if (showing != null) unawaited(_dispose(showing));
    });
    scheduleMicrotask(_preload);
    return InterstitialStatus.idle;
  }

  void _stopPreload() {
    _epoch++;
    _retry?.cancel();
    _retry = null;
    _retries = 0;
    final ready = _ready;
    _ready = null;
    if (ready != null) unawaited(_dispose(ready.ad));
  }

  bool _acceptLoad(int epoch) =>
      ref.mounted &&
      !_paused &&
      ref.read(_blockedReason) == null &&
      epoch == _epoch;

  Future<void> _preload() async {
    if (!ref.mounted ||
        _paused ||
        _loading ||
        _retry != null ||
        _ready != null ||
        _showing != null ||
        ref.read(_blockedReason) != null) {
      return;
    }
    final epoch = _epoch;
    final id = nextAdAttemptId();
    _loading = true;
    state = InterstitialStatus.loading;
    // 통계 전송은 SDK 로드와 별개로 처리한다.
    _record(AdEvent.loadStarted, id);
    try {
      final ad = await ref.read(interstitialAdLoaderProvider)!();
      if (!_acceptLoad(epoch)) {
        unawaited(_dispose(ad));
        return;
      }
      _ready = (id: id, ad: ad);
      _retries = 0;
      // 통계 전송 시 로드 성공과 실제 노출을 구분한다.
      _record(AdEvent.loaded, id);
      state = InterstitialStatus.ready;
    } catch (error) {
      if (!_acceptLoad(epoch)) return;
      // 통계에는 오류 코드만 전송한다.
      _record(
        AdEvent.loadFailed,
        id,
        errorCode: error is AdError ? error.code : -1,
      );
      state = InterstitialStatus.failed;
      if (_retries < _retrySeconds.length) {
        _retry = Timer(
          Duration(seconds: _retrySeconds[_retries++]),
          () {
            _retry = null;
            unawaited(_preload());
          },
        );
      }
    } finally {
      _loading = false;
      // 폐기한 요청이 끝난 뒤에만 새 요청을 허용한다.
      if (ref.mounted && epoch != _epoch) scheduleMicrotask(_preload);
    }
  }

  void showBeforeStart({
    required int roundId,
    required void Function() onContinue,
  }) {
    if (roundId <= _lastRound) return;
    _lastRound = roundId;
    final reason = _skipReason(roundId);
    if (reason != null) {
      // 통계 전송 시 빈도·활성 상태에 따른 제외는 기회로 세지 않는다.
      _record(
        AdEvent.skipped,
        nextAdAttemptId(),
        roundId: roundId,
        reason: reason,
      );
      onContinue();
      return;
    }

    final id = _ready?.id ?? nextAdAttemptId();
    // 통계 전송 시 준비 여부와 무관하게 자격을 통과한 기회를 기록한다.
    _record(AdEvent.opportunity, id, roundId: roundId);
    final ready = _ready;
    if (ready == null) {
      ref.read(adCountProvider.notifier).discardOpportunity(roundId);
      // 통계 전송 후 로드를 기다리지 않고 게임을 시작한다.
      _record(
        AdEvent.skipped,
        id,
        roundId: roundId,
        reason: AdSkipReason.notReady,
      );
      onContinue();
      scheduleMicrotask(_preload);
      return;
    }
    _ready = null;
    _showing = ready.ad;
    state = InterstitialStatus.showing;
    unawaited(_show(ready.ad, id, roundId, onContinue));
  }

  AdSkipReason? _skipReason(int roundId) {
    try {
      final counter = ref.read(adCountProvider.notifier);
      final frequency = counter.recordStart(roundId);
      if (frequency != null) return frequency;
      var reason = ref.read(_blockedReason);
      if (_showing != null) reason = AdSkipReason.busy;
      if (reason == null &&
          WidgetsBinding.instance.lifecycleState !=
              AppLifecycleState.resumed) {
        reason = AdSkipReason.inactive;
      }
      if (reason != null) counter.discardOpportunity(roundId);
      return reason;
    } catch (_) {
      return AdSkipReason.disabled;
    }
  }

  Future<void> _show(
    InterstitialAd ad,
    int id,
    int roundId,
    void Function() onContinue,
  ) async {
    var finished = false;
    var failed = false;
    var impressed = false;
    var paid = false;

    void finish([int? code]) {
      if (finished || !ref.mounted) return;
      finished = true;
      if (code != null) {
        failed = true;
        ref
            .read(adCountProvider.notifier)
            .discardOpportunity(roundId);
        // 통계 전송 시 표시 실패와 단순 닫힘을 구분한다.
        _record(
          AdEvent.showFailed,
          id,
          roundId: roundId,
          errorCode: code,
        );
      }
      _showing = null;
      unawaited(_dispose(ad));
      state = InterstitialStatus.idle;
      scheduleMicrotask(_preload);
      if (_lastRound == roundId) onContinue();
    }

    try {
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdImpression: (_) {
          if (impressed || failed || !ref.mounted) return;
          impressed = true;
          ref
              .read(adCountProvider.notifier)
              .recordImpression(roundId);
          // 통계 전송은 실제 노출된 판과 표시 시도에 귀속한다.
          _record(AdEvent.impression, id, roundId: roundId);
        },
        onAdDismissedFullScreenContent: (_) => finish(),
        onAdFailedToShowFullScreenContent: (_, error) =>
            finish(error.code),
      );
      ad.onPaidEvent = (_, amount, precision, currency) {
        if (!ref.mounted || failed || paid) return;
        paid = true;
        // 통계 전송 시 SDK 수익 단위와 정밀도를 유지한다.
        _record(
          AdEvent.paid,
          id,
          roundId: roundId,
          revenue: (
            valueMicros: amount,
            precision: precision,
            currencyCode: currency,
          ),
        );
      };
      await ad.show();
    } catch (error) {
      finish(error is AdError ? error.code : -1);
    }
  }

  // 통계 전송 시 일회용 전면 광고 한 개에 노출 ID 하나를 연결한다.
  void _record(
    AdEvent event,
    int id, {
    int? roundId,
    AdSkipReason? reason,
    int? errorCode,
    AdRevenue? revenue,
  }) {
    // 통계 전송은 게임 진행과 무관하게 처리한다.
    ref
        .read(monetizationRecorderProvider)
        .ad(
          event,
          attemptId: id,
          placement: AdPlacement.startInterstitial,
          roundId: roundId,
          impressionId: id,
          skipReason: reason,
          errorCode: errorCode,
          revenue: revenue,
        );
  }
}
