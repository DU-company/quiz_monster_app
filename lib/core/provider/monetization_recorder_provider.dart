import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart'
    show PrecisionType;
import 'package:quiz_monster/data/entities/quiz_entity.dart';

enum GameEvent {
  startConfirmed('game_start_confirmed'),
  playable('game_playable'),
  lastQuestionViewed('last_question_viewed'),
  completed('game_completed'),
  exit('game_exit'),
  resultViewed('result_viewed'),
  replayStarted('replay_started');

  final String key;
  const GameEvent(this.key);
}

enum AdEvent {
  loadStarted('ad_load_started'),
  loaded('ad_loaded'),
  loadFailed('ad_load_failed'),
  opportunity('ad_opportunity'),
  skipped('ad_skipped'),
  showFailed('ad_show_failed'),
  impression('ad_impression'),
  paid('ad_paid');

  final String key;
  const AdEvent(this.key);
}

enum RewardEvent {
  offered('reward_offered'),
  selected('reward_selected'),
  earned('reward_earned'),
  granted('reward_granted'),
  bonusStarted('bonus_started');

  final String key;
  const RewardEvent(this.key);
}

enum GameEntry { home, wishlist, replay, recommendation }

enum ExitReason { user, back }

enum AdPlacement {
  countdownBanner('banner'),
  homeBanner('banner'),
  resultBanner('banner'),
  resultInterstitial('interstitial'),
  bonusRewarded('rewarded');

  final String format;
  const AdPlacement(this.format);
}

enum AdSkipReason {
  firstGame,
  interval,
  count,
  rewarded,
  busy,
  inactive,
  adFree,
  disabled,
  restoring,
  notReady,
}

typedef AdRevenue = ({
  double valueMicros,
  String currencyCode,
  PrecisionType precision,
});

typedef MeasurementSession = ({
  int sessionId,
  TargetPlatform platform,
  String appVersion,
  int experimentGroup,
  Future<void> Function(Map<String, Object>) write,
});

// 동의·보관 정책 확정 전에는 운영 세션과 전송 경로를 만들지 않는다.
final measurementSessionProvider = Provider<MeasurementSession?>(
  (ref) => null,
);
final monetizationClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final monetizationRecorderProvider = Provider((ref) {
  try {
    return MonetizationRecorder._(
      ref.watch(measurementSessionProvider),
      ref.watch(monetizationClockProvider),
    );
  } catch (_) {
    return MonetizationRecorder._(null, DateTime.now);
  }
});

class MonetizationRecorder {
  MonetizationRecorder._(this._session, this._now);

  final MeasurementSession? _session;
  final DateTime Function() _now;

  // 세션이 바뀌면 Provider가 다시 생성된다. 원문 이벤트는 보관하지 않는다.
  final _seen = <(String, int, int?)>{};
  final _nextRoundByResult = <int, int>{};

  void game(
    GameEvent event, {
    required int roundId,
    required QuizType type,
    int? sourceRoundId,
    GameEntry? entry,
    int? questionNumber,
    ExitReason? exitReason,
  }) {
    if (_session == null ||
        roundId <= 0 ||
        _seen.contains((event.key, roundId, null))) {
      return;
    }
    if (sourceRoundId == roundId ||
        (sourceRoundId != null && sourceRoundId <= 0)) {
      return;
    }
    if (questionNumber != null && questionNumber <= 0) return;
    if (event == GameEvent.completed && type == QuizType.fly) return;
    if (event == GameEvent.completed &&
        _seen.contains((GameEvent.exit.key, roundId, null))) {
      return;
    }
    if (event == GameEvent.exit &&
        _seen.contains((GameEvent.completed.key, roundId, null))) {
      return;
    }

    // 결과 하나에는 실제 플레이에 도달한 첫 새 판만 연결한다.
    if (event == GameEvent.playable && sourceRoundId != null) {
      final next = _nextRoundByResult.putIfAbsent(
        sourceRoundId,
        () => roundId,
      );
      if (next != roundId) sourceRoundId = null;
    }
    if (event == GameEvent.replayStarted &&
        _nextRoundByResult[sourceRoundId] != roundId) {
      return;
    }

    // 통계 전송 시 게임 모델 대신 판 식별값과 진행 정보만 사용한다.
    _record(event.key, roundId, {
      'round_id': roundId,
      'quiz_type': type.name,
      if (sourceRoundId != null &&
          (event == GameEvent.playable ||
              event == GameEvent.replayStarted))
        'source_round_id': sourceRoundId,
      if (entry != null) 'entry': entry.name,
      if (questionNumber != null) 'question_number': questionNumber,
      if (exitReason != null) 'exit_reason': exitReason.name,
    });
  }

  void ad(
    AdEvent event, {
    required int attemptId,
    required AdPlacement placement,
    int? roundId,
    int? impressionId,
    AdSkipReason? skipReason,
    int? errorCode,
    AdRevenue? revenue,
  }) {
    if (roundId != null && roundId <= 0) return;
    if (event == AdEvent.skipped && skipReason == null) return;
    if ((event == AdEvent.loadFailed ||
            event == AdEvent.showFailed) &&
        errorCode == null) {
      return;
    }
    final needsImpression =
        event == AdEvent.impression || event == AdEvent.paid;
    if (needsImpression &&
        (impressionId == null || impressionId <= 0)) {
      return;
    }
    if (event == AdEvent.paid &&
        (revenue == null ||
            !revenue.valueMicros.isFinite ||
            !RegExp(r'^[A-Z]{3}$').hasMatch(revenue.currencyCode))) {
      return;
    }

    // 통계 전송 시 갱신된 배너 노출은 같은 로드 시도 안에서도 구분한다.
    _record(
      event.key,
      attemptId,
      {
        'attempt_id': attemptId,
        'placement': placement.name,
        'format': placement.format,
        if (roundId != null) 'round_id': roundId,
        if (needsImpression) 'impression_id': impressionId!,
        if (event == AdEvent.skipped && skipReason != null)
          'skip_reason': skipReason.name,
        if (errorCode != null) 'error_code': errorCode,
        if (event == AdEvent.paid && revenue != null) ...{
          'value_micros': revenue.valueMicros,
          'currency_code': revenue.currencyCode,
          'precision': revenue.precision.name,
        },
      },
      impressionId: needsImpression ? impressionId : null,
    );
  }

  void reward(
    RewardEvent event, {
    required int rewardId,
    required int roundId,
    int? attemptId,
  }) {
    if (roundId <= 0 || (attemptId != null && attemptId <= 0)) return;
    // 통계 전송은 실제 지급이나 복구를 제어하지 않는다.
    _record(event.key, rewardId, {
      'reward_id': rewardId,
      'round_id': roundId,
      if (attemptId != null) 'attempt_id': attemptId,
    });
  }

  // 통계 전송은 같은 세션의 동일 동작마다 한 번만 시도한다.
  void _record(
    String event,
    int id,
    Map<String, Object> fields, {
    int? impressionId,
  }) {
    final session = _session;
    if (session == null || session.sessionId <= 0 || id <= 0) return;
    if (!_seen.add((event, id, impressionId))) return;
    // 통계 전송 완료를 기다리지 않는다.
    unawaited(_send(session, event, fields));
  }

  // 통계 전송 실패는 게임 동작과 분리하고 원본 오류를 로그에 남기지 않는다.
  Future<void> _send(
    MeasurementSession session,
    String event,
    Map<String, Object> fields,
  ) async {
    try {
      // 통계 전송에 허용한 필드만 전달한다.
      await session.write(
        Map.unmodifiable({
          'event': event,
          'session_id': session.sessionId,
          'platform': session.platform.name,
          'app_version': session.appVersion,
          'experiment_group': session.experimentGroup,
          'occurred_at': _now().toUtc().toIso8601String(),
          ...fields,
        }),
      );
    } catch (_) {
      // 실패한 이벤트는 재시도하지 않는다.
    }
  }
}
