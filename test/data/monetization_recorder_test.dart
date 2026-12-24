import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart'
    show PrecisionType;
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';

void main() {
  late List<Map<String, Object>> events;
  setUp(() => events = []);

  MonetizationRecorder recorder({
    Future<void> Function(Map<String, Object>)? write,
    DateTime Function()? clock,
    int sessionId = 1,
  }) {
    final container = ProviderContainer(
      overrides: [
        measurementSessionProvider.overrideWithValue((
          sessionId: sessionId,
          platform: TargetPlatform.android,
          appVersion: '1.1.6+10106',
          experimentGroup: 0,
          write: write ?? (event) async => events.add(event),
        )),
        monetizationClockProvider.overrideWithValue(
          clock ?? () => DateTime.utc(2026, 12, 24),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container.read(monetizationRecorderProvider);
  }

  test('기본 설정에서는 운영 세션과 신규 기록을 만들지 않는다', () {
    var clockReads = 0;
    final container = ProviderContainer(
      overrides: [
        monetizationClockProvider.overrideWithValue(() {
          clockReads++;
          return DateTime.utc(2026);
        }),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(measurementSessionProvider), isNull);
    container
        .read(monetizationRecorderProvider)
        .game(
          GameEvent.startConfirmed,
          roundId: 1,
          type: QuizType.image,
        );
    expect(clockReads, 0);
  });

  test('6종의 시작은 판당 한 번만 기록하고 허용한 필드만 전달한다', () {
    final log = recorder();
    for (final type in QuizType.values) {
      for (var tap = 0; tap < 2; tap++) {
        log.game(
          GameEvent.startConfirmed,
          roundId: type.index + 1,
          type: type,
          entry: GameEntry.wishlist,
        );
      }
    }
    expect(events, hasLength(6));
    for (final type in QuizType.values) {
      expect(events[type.index], {
        'event': 'game_start_confirmed',
        'session_id': 1,
        'platform': 'android',
        'app_version': '1.1.6+10106',
        'experiment_group': 0,
        'occurred_at': '2026-12-24T00:00:00.000Z',
        'round_id': type.index + 1,
        'quiz_type': type.name,
        'entry': 'wishlist',
      });
    }
    expect(() => events.first.clear(), throwsUnsupportedError);
  });

  test('완료와 이탈은 배타적이고 재시작은 원래 판과 새 판을 구분한다', () {
    final log = recorder();
    for (final event in [
      GameEvent.playable,
      GameEvent.lastQuestionViewed,
      GameEvent.completed,
      GameEvent.exit,
      GameEvent.resultViewed,
    ]) {
      log.game(event, roundId: 1, type: QuizType.question);
    }
    log.game(
      GameEvent.replayStarted,
      roundId: 2,
      type: QuizType.question,
    );
    log.game(
      GameEvent.playable,
      roundId: 2,
      sourceRoundId: 1,
      type: QuizType.question,
    );
    log.game(
      GameEvent.replayStarted,
      roundId: 2,
      sourceRoundId: 1,
      type: QuizType.question,
    );
    log.game(
      GameEvent.exit,
      roundId: 2,
      type: QuizType.question,
      exitReason: ExitReason.back,
    );
    log.game(
      GameEvent.completed,
      roundId: 2,
      type: QuizType.question,
    );
    log.game(GameEvent.completed, roundId: 3, type: QuizType.fly);
    expect(events.map((e) => e['event']), [
      'game_playable',
      'last_question_viewed',
      'game_completed',
      'result_viewed',
      'game_playable',
      'replay_started',
      'game_exit',
    ]);
    expect(events[5]['source_round_id'], 1);
    expect(events[5]['round_id'], 2);
    expect(events.last['exit_reason'], 'back');
  });

  test('한 결과는 실제 첫 플레이에 도달한 새 판 하나에만 연결한다', () {
    final log = recorder();
    for (final id in [2, 3]) {
      for (final event in [
        GameEvent.replayStarted,
        GameEvent.playable,
        GameEvent.replayStarted,
      ]) {
        log.game(
          event,
          roundId: id,
          sourceRoundId: 1,
          type: QuizType.image,
        );
      }
    }
    expect(events.map((e) => e['event']), [
      'game_playable',
      'replay_started',
      'game_playable',
    ]);
    expect(events.map((e) => e['source_round_id']), [1, 1, null]);
  });

  test('전송이 지연되거나 동기·비동기 예외가 나도 다음 동작이 진행된다', () async {
    final pending = Completer<void>();
    final log = recorder(
      write: (event) {
        events.add(event);
        return switch (event['round_id']) {
          1 => pending.future,
          2 => throw StateError('sync'),
          3 => Future.error(StateError('async')),
          _ => Future.value(),
        };
      },
    );
    for (final id in [1, 1, 2, 2, 3, 4]) {
      log.game(GameEvent.playable, roundId: id, type: QuizType.pass);
    }
    expect(events.map((e) => e['round_id']), [1, 2, 3, 4]);
    pending.completeError(StateError('late'));
    await Future<void>.delayed(Duration.zero);
    expect(events, hasLength(4));
  });

  test('세션과 판 식별값 누락 및 시각 조회 실패를 격리한다', () {
    for (final log in [
      recorder(sessionId: 0),
      recorder(clock: () => throw StateError('clock')),
      recorder(),
      recorder(sessionId: 2),
    ]) {
      log.game(GameEvent.playable, roundId: 0, type: QuizType.liar);
      log.game(GameEvent.playable, roundId: 1, type: QuizType.liar);
    }
    expect(events.map((e) => e['session_id']), [1, 2]);
  });

  test('로드·기회·생략·실패는 노출과 구분하며 오류 원문을 받지 않는다', () {
    final log = recorder();
    const placement = AdPlacement.resultInterstitial;
    log.ad(AdEvent.loadStarted, attemptId: 1, placement: placement);
    log.ad(
      AdEvent.loadFailed,
      attemptId: 1,
      placement: placement,
      errorCode: 3,
    );
    log.ad(AdEvent.opportunity, attemptId: 1, placement: placement);
    log.ad(
      AdEvent.skipped,
      attemptId: 1,
      placement: placement,
      skipReason: AdSkipReason.notReady,
    );
    log.ad(AdEvent.loaded, attemptId: 2, placement: placement);
    log.ad(
      AdEvent.showFailed,
      attemptId: 2,
      placement: placement,
      errorCode: 2,
    );
    expect(events.map((e) => e['event']), [
      'ad_load_started',
      'ad_load_failed',
      'ad_opportunity',
      'ad_skipped',
      'ad_loaded',
      'ad_show_failed',
    ]);
    expect(events[1]['error_code'], 3);
    expect(events[3]['skip_reason'], 'notReady');
    expect(events.last['format'], 'interstitial');
  });

  test('배너 갱신은 별도 노출로 세고 동일 노출의 수익 콜백은 한 번만 보존한다', () {
    final log = recorder();
    for (final id in [null, 1, 1, 2]) {
      for (final event in [AdEvent.impression, AdEvent.paid]) {
        log.ad(
          event,
          attemptId: 1,
          placement: AdPlacement.countdownBanner,
          impressionId: id,
          revenue: (
            valueMicros: 124.5,
            currencyCode: 'USD',
            precision: PrecisionType.estimated,
          ),
        );
      }
    }
    expect(events.map((e) => e['event']), [
      'ad_impression',
      'ad_paid',
      'ad_impression',
      'ad_paid',
    ]);
    expect(events.first.containsKey('value_micros'), isFalse);
    expect(events.last['impression_id'], 2);
    expect(events.last['value_micros'], 124.5);
    expect(events.last['currency_code'], 'USD');
    expect(events.last['precision'], 'estimated');
  });

  test('광고 시도와 지급 건의 번호가 같아도 각 보상 단계는 지급 건별 한 번이다', () {
    final log = recorder();
    for (final event in RewardEvent.values) {
      for (final attempt in [1, 2]) {
        log.reward(
          event,
          roundId: 1,
          attemptId: attempt,
          rewardId: 1,
        );
      }
    }
    log.reward(RewardEvent.offered, roundId: 1, rewardId: 2);
    expect(events.map((e) => e['event']), [
      'reward_offered',
      'reward_selected',
      'reward_earned',
      'reward_granted',
      'bonus_started',
      'reward_offered',
    ]);
    expect(events.last['reward_id'], 2);
  });
}
