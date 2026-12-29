import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/data/models/app_update.dart';
import 'package:quiz_monster/data/repositories/app_update_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

final appMarketProvider = Provider<AppMarket?>((ref) {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => AppMarket.android,
    TargetPlatform.iOS => AppMarket.ios,
    _ => null,
  };
});

final openStoreProvider = Provider(
  (ref) =>
      (Uri uri) =>
          launchUrl(uri, mode: LaunchMode.externalApplication),
);

final appUpdateProvider =
    AsyncNotifierProvider<AppUpdateViewModel, AppUpdate?>(
      AppUpdateViewModel.new,
    );

class AppUpdateViewModel extends AsyncNotifier<AppUpdate?> {
  static const _lastPromptKey = 'app_update.last_optional_prompt';
  bool _checking = false;
  String? _lastPrompt;

  bool get blocksReview =>
      _checking || state.isLoading || state.value != null;

  @override
  Future<AppUpdate?> build() => _check();

  Future<void> refresh() async {
    if (_checking || state.isLoading) return;
    _checking = true;
    try {
      final next = await _check();
      if (ref.mounted) state = AsyncData(next);
    } finally {
      _checking = false;
    }
  }

  Future<AppUpdate?> _check() async {
    final market = ref.read(appMarketProvider);
    if (market == null) return null;
    try {
      final update = await ref
          .read(appUpdateRepositoryProvider)
          .check(market)
          .timeout(const Duration(seconds: 4));
      if (!ref.mounted || update == null || update.mandatory) {
        return update;
      }

      // 같은 날 이미 본 선택 안내도 필수로 바뀌면 위에서 즉시 반환한다.
      final today = clock.now().toIso8601String().split('T').first;
      final key = '${market.name}:${update.latest}:$today';
      if (_lastPrompt != key) {
        try {
          final prefs = await SharedPreferences.getInstance().timeout(
            const Duration(seconds: 1),
          );
          if (prefs.getString(_lastPromptKey) == key) return null;
          if (!ref.mounted) return null;
          unawaited(
            prefs
                .setString(_lastPromptKey, key)
                .catchError((_) => false),
          );
        } catch (_) {
          // 저장소 장애 시에도 실행 중에는 한 번만 안내한다.
        }
        _lastPrompt = key;
        return update;
      }
      // 앱 복귀만으로 아직 응답하지 않은 안내를 닫지 않는다.
      final visible = state.value;
      return visible != null &&
              !visible.mandatory &&
              visible.latest == update.latest
          ? update
          : null;
    } catch (_) {
      // 처음에는 진입을 허용하되, 확인한 필수 정책은 재조회 성공 전까지 유지한다.
      return ref.mounted ? state.value : null;
    }
  }

  void dismissOptional() {
    if (state.value?.mandatory == false) {
      state = const AsyncData(null);
    }
  }

  Future<bool> openStore() async {
    final market = ref.read(appMarketProvider);
    if (market == null) return false;
    final prompt = state.value;
    try {
      final opened = await ref.read(openStoreProvider)(
        Uri.parse(market.url),
      );
      if (opened &&
          ref.mounted &&
          state.value?.latest == prompt?.latest) {
        dismissOptional();
      }
      return opened;
    } catch (_) {
      return false;
    }
  }
}
