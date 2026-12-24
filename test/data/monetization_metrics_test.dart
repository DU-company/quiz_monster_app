import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart'
    show PrecisionType;
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';

import 'quiz_statistics_test.dart' show FakeStatisticsSource, quiz;

// M-03의 합성 데이터. 실제 사용자 식별자나 분석 저장소는 사용하지 않는다.
typedef _Scope = ({String app, String day, int group});
typedef _Revenue = (_Scope, String, num);

class _SkipAd extends InterstitialAdViewModel {
  @override
  InterstitialStatus build() => InterstitialStatus.idle;

  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) => onContinue();
}

double? _ratio(num value, int total) =>
    total == 0 ? null : value / total;

double? _rate<T>(Iterable<T?> pool, Iterable<T?> hits) {
  final ids = pool.toSet();
  final reached = hits.toSet();
  if (ids.contains(null) || reached.contains(null)) return null;
  return _ratio(ids.intersection(reached).length, ids.length);
}

double? _arpdau(
  _Scope scope,
  List<_Revenue> revenue,
  List<(_Scope, String?)> active,
) {
  final users = {
    for (final (key, user) in active)
      if (key == scope) user,
  };
  final rows = revenue.where((row) => row.$1 == scope);
  if (users.contains(null) ||
      rows.map((row) => row.$2).toSet().length != 1) {
    return null;
  }
  final micros = rows.fold<num>(0, (sum, row) => sum + row.$3);
  return _ratio(micros / 1000000, users.length);
}

void main() {
  const scope = (app: 'quiz', day: '2026-12-10', group: 0);
  const active = [(scope, 'u1'), (scope, 'u1'), (scope, 'u2')];
  late List<Map<String, Object>> events;
  late FakeStatisticsSource legacy;
  setUp(() {
    events = [];
    legacy = FakeStatisticsSource();
  });

  ProviderContainer session(int id) {
    final app = ProviderContainer(
      overrides: [
        quizStatisticsDataSourceProvider.overrideWithValue(legacy),
        interstitialAdViewModelProvider.overrideWith(_SkipAd.new),
        measurementSessionProvider.overrideWithValue((
          sessionId: id,
          platform: TargetPlatform.android,
          appVersion: 'test',
          experimentGroup: scope.group,
          write: (event) async => events.add(event),
        )),
        monetizationClockProvider.overrideWithValue(
          () => DateTime.parse('${scope.day}T00:00:00Z'),
        ),
      ],
    );
    addTearDown(app.dispose);
    return app;
  }

  test('광고 ARPDAU는 같은 앱·날짜·집단의 금액과 고유 사용자만 계산한다', () {
    const other = [
      (app: 'account', day: '2026-12-10', group: 0),
      (app: 'quiz', day: '2026-12-11', group: 0),
      (app: 'quiz', day: '2026-11-10', group: 0),
      (app: 'quiz', day: '2026-12-10', group: 1),
    ];
    final revenue = [
      (scope, 'USD', 40000),
      (scope, 'USD', 60000),
      for (final key in other) (key, 'USD', 1000000),
    ];
    final users = [...active, for (final key in other) (key, 'u3')];
    expect(_arpdau(scope, revenue, users), closeTo(0.05, 1e-9));
  });

  test('앱 실적 미확인·통화 혼합·식별자 누락·분모 0과 실제 수익 0을 구분한다', () {
    const account = (app: 'account', day: '2026-12-10', group: 0);
    const zero = [(scope, 'USD', 0)];
    expect(_arpdau(scope, zero, active), 0);
    expect(_arpdau(scope, [(account, 'USD', 900)], active), isNull);
    expect(
      _arpdau(scope, [...zero, (scope, 'KRW', 1)], active),
      isNull,
    );
    expect(_arpdau(scope, zero, [(scope, null)]), isNull);
    expect(_arpdau(scope, zero, []), isNull);
    expect(_rate([], []), isNull);
    expect(_rate(['r1'], [null]), isNull);
  });

  test('판 기록과 기존 시작을 대조하고 빈 세션과 파리를 지표별로 구분한다', () {
    // 세션 3은 앱을 열었으나 게임을 시작하지 않았다.
    const sessions = {1, 2, 3};
    for (final id in sessions) {
      final app = session(id);
      if (id == 3) continue;
      final rounds = app.read(quizRoundProvider.notifier);
      void start({bool replay = false, bool fly = false}) {
        app.read(selectedQuizProvider.notifier).state = fly
            ? quiz(2, QuizType.fly)
            : quiz(1);
        rounds.start(
          duration: const Duration(seconds: 5),
          replay: replay,
          onContinue: () {},
        );
      }

      void finish(int round, {bool view = true}) {
        rounds.playable(round);
        rounds.playable(round);
        rounds.lastQuestion(round, 1);
        expect(rounds.complete(round, count: 1), isTrue);
        if (view) rounds.resultViewed(round);
      }

      start();
      finish(1);
      start(replay: true);
      if (id == 2) {
        rounds.exit(2); // 재시작을 확정했지만 첫 문항이 표시되지 않았다.
        continue;
      }
      finish(2);
      rounds.prepare(GameEntry.recommendation);
      start(fly: true);
      rounds.playable(3);
      rounds.exit(3);
      rounds.prepare(GameEntry.home);
      start();
      finish(4, view: false);
      rounds.prepare(GameEntry.home);
      start();
      rounds.playable(5);
      rounds.exit(5);
    }

    // 세션마다 판 번호가 다시 1부터 시작한다.
    Iterable<(int, int)> ids(
      GameEvent event, {
      bool excludeFly = false,
      bool origins = false,
    }) sync* {
      for (final row in events) {
        if (row['event'] != event.key) continue;
        if (excludeFly && row['quiz_type'] == 'fly') continue;
        if (origins && !row.containsKey('source_round_id')) continue;
        final key = origins ? 'source_round_id' : 'round_id';
        yield (row['session_id'] as int, row[key] as int);
      }
    }

    final starts = ids(GameEvent.startConfirmed);
    final playable = ids(GameEvent.playable);
    final eligible = ids(GameEvent.playable, excludeFly: true);
    final completed = ids(GameEvent.completed);
    final results = ids(GameEvent.resultViewed);
    final replay = ids(GameEvent.playable, origins: true);
    final same = ids(GameEvent.replayStarted, origins: true);
    expect(legacy.ids, [1, 1, 2, 1, 1, 1, 1]);
    expect(starts, hasLength(legacy.ids.length));
    expect(playable, hasLength(6));
    expect(_rate(starts, playable), 6 / 7);
    expect(_rate(eligible, completed), 4 / 5);
    expect(_rate(completed, results), 3 / 4);
    expect(replay, [(1, 1), (1, 2)]);
    expect(_rate(results, replay), 2 / 3);
    expect(_rate(results, same), 1 / 3);
    expect(_ratio(playable.toSet().length, sessions.length), 6 / 3);
  });

  test('다른 퀴즈도 같은 세션의 실제 다음 판이면 원래 결과당 한 번만 센다', () {
    const results = {'r1': 's1', 'r2': 's1', 'r3': 's2'};
    const next = [
      (origin: 'r1', session: 's1', kind: 'replay'),
      (origin: 'r1', session: 's1', kind: 'replay'),
      (origin: 'r2', session: 's1', kind: 'other'),
      (origin: 'r3', session: 's3', kind: 'other'),
    ];
    final replayed = [
      for (final n in next)
        if (results[n.origin] == n.session) n.origin,
    ];
    expect(_rate(results.keys, replayed), 2 / 3);
    final sameQuiz = next.where(
      (n) => n.kind == 'replay' && results[n.origin] == n.session,
    );
    expect(_rate(results.keys, sameQuiz.map((n) => n.origin)), 1 / 3);
  });

  test('전면 기회와 배너 갱신을 구분하고 SDK 수익을 AdMob과 대조한다', () {
    final log = session(1).read(monetizationRecorderProvider);
    const full = AdPlacement.startInterstitial;
    const banner = AdPlacement.resultBanner;
    log.ad(
      AdEvent.skipped,
      attemptId: 1,
      placement: full,
      skipReason: AdSkipReason.firstGame,
    );
    for (final id in [2, 3, 4]) {
      log.ad(AdEvent.opportunity, attemptId: id, placement: full);
    }
    log.ad(
      AdEvent.skipped,
      attemptId: 2,
      placement: full,
      skipReason: AdSkipReason.notReady,
    );
    log.ad(
      AdEvent.showFailed,
      attemptId: 3,
      placement: full,
      errorCode: 1,
    );
    for (final (placement, attempt, impression, micros) in [
      (full, 4, 1, 60000.0),
      (full, 4, 1, 60000.0),
      (banner, 5, 1, 15000.5),
      (banner, 5, 1, 15000.5),
      (banner, 5, 2, 24999.5),
    ]) {
      log.ad(
        AdEvent.impression,
        attemptId: attempt,
        placement: placement,
        impressionId: impression,
      );
      log.ad(
        AdEvent.paid,
        attemptId: attempt,
        placement: placement,
        impressionId: impression,
        revenue: (
          valueMicros: micros,
          currencyCode: 'USD',
          precision: PrecisionType.estimated,
        ),
      );
    }
    Iterable<int> attempts(AdEvent event, AdPlacement placement) =>
        events
            .where(
              (row) =>
                  row['event'] == event.key &&
                  row['placement'] == placement.name,
            )
            .map((row) => row['attempt_id'] as int);
    final opportunities = attempts(AdEvent.opportunity, full);
    final shown = attempts(AdEvent.impression, full);
    expect(opportunities, [2, 3, 4]);
    expect(shown, [4]);
    expect(_rate(opportunities, shown), 1 / 3);
    expect(attempts(AdEvent.impression, banner), [5, 5]);

    final paid = events.where((row) => row['event'] == 'ad_paid');
    expect(paid.map((row) => row['impression_id']), [1, 1, 2]);
    expect(
      paid.map((row) => row['precision']),
      everyElement('estimated'),
    );
    final sdk = [
      for (final row in paid)
        (
          (
            app: scope.app,
            day: (row['occurred_at'] as String).split('T').first,
            group: row['experiment_group'] as int,
          ),
          row['currency_code'] as String,
          row['value_micros'] as double,
        ),
    ];
    // 같은 범위의 AdMob 합계는 대조에만 사용한다.
    const report = [(scope, 'USD', 100000)];
    expect(sdk.map((row) => row.$2), everyElement(report.single.$2));
    expect(
      _arpdau(scope, sdk, active),
      _arpdau(scope, report, active),
    );
    expect(_arpdau(scope, sdk, active), closeTo(0.05, 1e-9));
  });

  test('D1·D7은 관찰을 마친 집단의 해당 날짜 재방문만 계산한다', () {
    const throughDay = 10;
    const firstDay = {'u1': 1, 'u2': 3, 'u3': 9, 'u4': 10};
    const visits = {('u1', 2), ('u1', 8), ('u2', 9), ('u3', 10)};
    double? retention(int offset) {
      final cohort = firstDay.keys.where(
        (id) => firstDay[id]! + offset <= throughDay,
      );
      return _rate(
        cohort,
        cohort.where(
          (id) => visits.contains((id, firstDay[id]! + offset)),
        ),
      );
    }

    expect(retention(1), 2 / 3);
    expect(retention(7), 1 / 2);
    expect(retention(14), isNull);
  });
}
