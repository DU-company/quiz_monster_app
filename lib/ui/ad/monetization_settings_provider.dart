import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MonetizationFeature {
  countdownBanner,
  homeBanner,
  resultBanner,
  miniGameBanner,
  interstitial,
}

// 홈 배너만 기본적으로 끄고 배치별로 독립 제어한다.
final monetizationSettingsProvider =
    Provider<AsyncValue<Set<MonetizationFeature>>>(
      (ref) => const AsyncData({
        MonetizationFeature.countdownBanner,
        MonetizationFeature.resultBanner,
        MonetizationFeature.miniGameBanner,
        MonetizationFeature.interstitial,
      }),
    );

final monetizationEnabledProvider =
    Provider.family<bool, MonetizationFeature>((ref, feature) {
      try {
        final settings = ref.watch(monetizationSettingsProvider);
        // 갱신 중이거나 실패한 경우 이전에 허용한 설정도 사용하지 않는다.
        if (settings.isLoading || settings.hasError) return false;
        return settings.value?.contains(feature) ?? false;
      } catch (_) {
        return false;
      }
    });
