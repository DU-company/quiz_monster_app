import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MonetizationFeature {
  countdownBanner,
  homeBanner,
  resultBanner,
  interstitial,
  bonusOffer,
}

// 기존 카운트다운 배너만 기본 허용한다. 지급된 보상의 복구는 이 설정과 독립적이다.
final monetizationSettingsProvider =
    Provider<AsyncValue<Set<MonetizationFeature>>>(
      (ref) => const AsyncData({MonetizationFeature.countdownBanner}),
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
