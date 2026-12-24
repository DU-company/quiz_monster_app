import 'package:flutter_test/flutter_test.dart';

// M-03의 합성 데이터. 실제 사용자 식별자나 분석 저장소는 사용하지 않는다.
typedef _Scope = ({String app, int day, String group});
typedef _Revenue = (_Scope, String, int);

double? _ratio(num value, int total) =>
    total == 0 ? null : value / total;

double? _rate(Iterable<String?> pool, Iterable<String?> hits) {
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
  final micros = rows.fold<int>(0, (sum, row) => sum + row.$3);
  return _ratio(micros / 1000000, users.length);
}

void main() {
  const scope = (app: 'quiz', day: 10, group: 'a');
  const active = [(scope, 'u1'), (scope, 'u1'), (scope, 'u2')];

  test('광고 ARPDAU는 같은 앱·날짜·집단의 금액과 고유 사용자만 계산한다', () {
    const other = [
      (app: 'account', day: 10, group: 'a'),
      (app: 'quiz', day: 11, group: 'a'),
      (app: 'quiz', day: 10, group: 'b'),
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
    const account = (app: 'account', day: 10, group: 'a');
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

  test('시작·첫 표시·완료·결과·세션은 서로 다른 분모를 쓴다', () {
    const starts = ['a', 'b', 'c', 'fly', 'loadError'];
    const playable = ['a', 'b', 'c', 'fly', 'a'];
    const completed = ['a', 'b'];
    const results = ['a'];
    expect(_rate(starts, playable), 4 / 5);
    final eligible = playable.where((id) => id != 'fly');
    expect(_rate(eligible, completed), 2 / 3);
    expect(_rate(completed, results), 1 / 2);
    const sessions = {'s1', 's2', 's3'};
    expect(_ratio(playable.toSet().length, sessions.length), 4 / 3);
  });

  test('다른 퀴즈도 같은 세션의 실제 다음 판이면 원래 결과당 한 번만 센다', () {
    const results = {'r1': 's1', 'r2': 's1', 'r3': 's2'};
    const next = [
      (origin: 'r1', session: 's1', kind: 'replay'),
      (origin: 'r1', session: 's1', kind: 'replay'),
      (origin: 'r2', session: 's1', kind: 'other'),
      (origin: 'r3', session: 's2', kind: 'bonus'),
      (origin: 'r3', session: 's3', kind: 'other'),
    ];
    final replayed = [
      for (final n in next)
        if (results[n.origin] == n.session && n.kind != 'bonus')
          n.origin,
    ];
    expect(_rate(results.keys, replayed), 2 / 3);
  });

  test('전면 노출·보상 선택·지급은 각각 기회·제안·획득 건을 기준으로 중복을 제거한다', () {
    expect(_rate(['o1', 'o2'], ['o1', 'o1', 'banner']), 1 / 2);
    expect(_rate(['a', 'b', 'c'], ['b', 'c']), 2 / 3);
    expect(_rate(['g1', 'g1', 'g2'], ['g1', 'g1']), 1 / 2);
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
