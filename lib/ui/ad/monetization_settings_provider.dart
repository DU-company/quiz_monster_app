import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MonetizationFeature {
  countdownBanner,
  homeBanner,
  resultBanner,
  interstitial,
}

// 기존 두 배치만 허용하고 홈·결과 배너는 별도로 관리한다.
final monetizationSettingsProvider =
    Provider<AsyncValue<Set<MonetizationFeature>>>(
      (ref) => const AsyncData({
        MonetizationFeature.countdownBanner,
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
