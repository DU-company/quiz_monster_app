import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';

Set<MonetizationFeature> enabledFeatures(
  ProviderContainer container,
) {
  return {
    for (final feature in MonetizationFeature.values)
      if (container.read(monetizationEnabledProvider(feature)))
        feature,
  };
}

void main() {
  test('기본 설정은 시작 전 전면 광고와 카운트다운·결과·미니게임 배너를 허용하고 홈 배너만 끈다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(enabledFeatures(container), {
      MonetizationFeature.countdownBanner,
      MonetizationFeature.resultBanner,
      MonetizationFeature.miniGameBanner,
      MonetizationFeature.interstitial,
    });
  });

  test('다섯 배치는 32개 조합에서 독립적으로 전환된다', () {
    final features = MonetizationFeature.values;
    expect(features, hasLength(5));
    for (var mask = 0; mask < (1 << features.length); mask++) {
      final enabled = {
        for (final feature in features)
          if ((mask & (1 << feature.index)) != 0) feature,
      };
      final container = ProviderContainer(
        overrides: [
          monetizationSettingsProvider.overrideWithValue(
            AsyncData(enabled),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(enabledFeatures(container), enabled);
    }
  });

  test('설정 갱신 중과 조회 실패에는 이전 허용값을 쓰지 않는다', () {
    AsyncValue<Set<MonetizationFeature>> settings = const AsyncData({
      MonetizationFeature.interstitial,
    });
    final container = ProviderContainer(
      overrides: [
        monetizationSettingsProvider.overrideWith((ref) => settings),
      ],
    );
    addTearDown(container.dispose);
    expect(enabledFeatures(container), {
      MonetizationFeature.interstitial,
    });

    settings = const AsyncLoading();
    container.invalidate(monetizationSettingsProvider);
    expect(enabledFeatures(container), isEmpty);

    settings = AsyncError(StateError('offline'), StackTrace.current);
    container.invalidate(monetizationSettingsProvider);
    expect(enabledFeatures(container), isEmpty);

    settings = const AsyncData({MonetizationFeature.homeBanner});
    container.invalidate(monetizationSettingsProvider);
    expect(enabledFeatures(container), {
      MonetizationFeature.homeBanner,
    });
  });

  test('설정 공급자가 동기 예외를 던지면 모든 기능을 끈다', () {
    final container = ProviderContainer(
      overrides: [
        monetizationSettingsProvider.overrideWith(
          (ref) => throw StateError('unavailable'),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(enabledFeatures(container), isEmpty);
  });
}
