import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final adCountPreferencesProvider =
    Provider<Future<SharedPreferences> Function()>(
      (ref) => SharedPreferences.getInstance,
    );

final adCountProvider = NotifierProvider<AdCountNotifier, int>(
  AdCountNotifier.new,
);

class AdCountNotifier extends Notifier<int> {
  static const _key = 'startInterstitial.frequency.v1';
  static const _minStarts = 3;

  SharedPreferences? _prefs;
  bool _restoring = false;
  Future<void> _writes = Future.value();

  int _lastRoundId = 0;
  int _sessionStarts = 0;
  final _eligibleStarts = <int, int>{};

  @override
  int build() {
    unawaited(_restore());
    return 0;
  }

  Future<void> _restore() async {
    if (_restoring) return;
    _restoring = true;
    try {
      final prefs = await ref.read(adCountPreferencesProvider)();
      if (!ref.mounted) return;
      final raw = prefs.getString(_key);
      var previous = 0;
      if (raw != null) {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        // 기존 저장값에서도 노출 시각은 무시하고 시작 횟수만 복원한다.
        previous = saved['starts'] as int;
        if (previous < 0) return;
      }
      _prefs = prefs;
      // 복원 중 확정한 시작은 합산하되 이미 지난 판에 광고를 띄우지 않는다.
      state = previous + _sessionStarts;
      if (_sessionStarts > 0) _save();
    } catch (_) {
      // 원본을 덮어쓰지 않고 다음 시작에서 복원을 다시 시도한다.
    } finally {
      _restoring = false;
    }
  }

  AdSkipReason? recordStart(int roundId) {
    if (roundId <= _lastRoundId) return AdSkipReason.busy;
    _lastRoundId = roundId;
    _sessionStarts++;
    state++;
    if (_prefs == null) {
      unawaited(_restore());
    } else {
      _save();
    }

    if (_sessionStarts == 1) return AdSkipReason.firstGame;
    if (_prefs == null) return AdSkipReason.restoring;
    if (state < _minStarts) return AdSkipReason.count;
    _eligibleStarts[roundId] = _sessionStarts;
    return null;
  }

  void discardOpportunity(int roundId) {
    _eligibleStarts.remove(roundId);
  }

  void recordImpression(int roundId) {
    final start = _eligibleStarts[roundId];
    if (start == null) return;
    // 늦은 노출 콜백은 해당 판 이후에 시작한 횟수를 지우지 않는다.
    _eligibleStarts.removeWhere((id, _) => id <= roundId);
    state = _sessionStarts - start;
    _save();
  }

  void _save() {
    final prefs = _prefs!;
    // 이전 쓰기가 최신 횟수를 덮어쓰지 않게 순서대로 저장한다.
    final snapshot = jsonEncode({'starts': state});
    _writes = _writes.then((_) async {
      try {
        await prefs.setString(_key, snapshot);
      } catch (_) {
        // 메모리의 누적값은 유지하고 다음 변경 때 전체 값을 다시 쓴다.
      }
    });
  }
}
