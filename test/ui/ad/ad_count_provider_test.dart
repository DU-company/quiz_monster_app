import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedPreferences implements SharedPreferences {
  final firstWrite = Completer<bool>();
  final writes = <String>[];

  @override
  String? getString(String key) => null;

  @override
  Future<bool> setString(String key, String value) {
    writes.add(value);
    if (writes.length == 1) return firstWrite.future;
    if (writes.length == 2) throw StateError('write failed');
    return Future.value(true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

void main() {
  late DateTime now;
  setUp(() {
    now = DateTime.utc(2026, 12, 24);
    SharedPreferences.setMockInitialValues({'adCount': 3});
  });

  ProviderContainer launch({
    Future<SharedPreferences> Function()? open,
  }) {
    final container = ProviderContainer(
      overrides: [
        monetizationClockProvider.overrideWithValue(() => now),
        if (open != null)
          adCountPreferencesProvider.overrideWithValue(open),
      ],
    );
    addTearDown(container.dispose);
    container.read(adCountProvider);
    return container;
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('이전 adCount를 이관하지 않고 첫 판과 두 번째 판은 생략한다', () async {
    final app = launch();
    final count = app.read(adCountProvider.notifier);
    await settle();
    expect(app.read(adCountProvider), 0);
    expect(count.recordStart(1), AdSkipReason.firstGame);
    expect(count.recordStart(1), AdSkipReason.busy);
    expect(count.recordStart(2), AdSkipReason.count);
    expect(count.recordStart(3), isNull);
    // 미준비·실패로 실제 노출이 없으면 다음 판에서도 자격을 유지한다.
    expect(count.recordStart(4), isNull);
    expect(app.read(adCountProvider), 4);
    expect(
      (await SharedPreferences.getInstance()).getInt('adCount'),
      3,
    );
  });

  test('재실행 때 복원된 횟수가 충분해도 첫 판은 보호한다', () async {
    final before = launch().read(adCountProvider.notifier);
    await settle();
    for (var id = 1; id <= 3; id++) {
      before.recordStart(id);
    }
    await settle();
    final app = launch();
    await settle();
    final count = app.read(adCountProvider.notifier);
    expect(app.read(adCountProvider), 3);
    expect(count.recordStart(1), AdSkipReason.firstGame);
    expect(count.recordStart(2), isNull);
  });

  test('노출 이후 횟수와 간격을 복원하고 정확히 5분부터 허용한다', () async {
    final app = launch();
    final before = app.read(adCountProvider.notifier);
    await settle();
    for (var id = 1; id <= 3; id++) {
      before.recordStart(id);
    }
    before.recordImpression(3);
    expect(app.read(adCountProvider), 0);
    before.recordStart(4);
    await settle();

    final next = launch();
    await settle();
    expect(next.read(adCountProvider), 1);
    final count = next.read(adCountProvider.notifier);
    expect(count.recordStart(1), AdSkipReason.firstGame);
    now = now.add(const Duration(minutes: 4, seconds: 59));
    expect(count.recordStart(2), AdSkipReason.interval);
    now = now.add(const Duration(seconds: 1));
    expect(count.recordStart(3), isNull);
    count.recordImpression(3);
    now = now.add(const Duration(minutes: 5));
    expect(count.recordStart(4), AdSkipReason.count);
    expect(count.recordStart(5), AdSkipReason.count);
    expect(count.recordStart(6), isNull);
  });

  test('늦은 노출은 해당 판까지만 초기화하고 중복 노출은 시각도 바꾸지 않는다', () async {
    final app = launch();
    final count = app.read(adCountProvider.notifier);
    await settle();
    for (final id in [1, 3, 5, 9]) {
      count.recordStart(id);
    }
    count.recordImpression(5);
    expect(app.read(adCountProvider), 1);
    now = now.add(const Duration(minutes: 5));
    count.recordImpression(5);
    expect(count.recordStart(10), AdSkipReason.count);
    expect(count.recordStart(11), isNull);
    count.recordImpression(11);
    count.recordStart(12);
    count.recordImpression(9);
    expect(app.read(adCountProvider), 1);
  });

  test('복원 실패와 지연 중 시작한 판을 한 번씩 합치고 광고는 생략한다', () async {
    final before = launch().read(adCountProvider.notifier);
    await settle();
    before.recordStart(1);
    await settle();
    final restore = Completer<SharedPreferences>();
    var attempts = 0;
    final app = launch(
      open: () {
        if (++attempts == 1) {
          return Future.error(StateError('offline'));
        }
        return restore.future;
      },
    );
    final count = app.read(adCountProvider.notifier);
    await settle();
    expect(count.recordStart(1), AdSkipReason.firstGame);
    expect(count.recordStart(2), AdSkipReason.restoring);
    expect(count.recordStart(3), AdSkipReason.restoring);
    expect(app.read(adCountProvider), 3);
    expect(attempts, 2);
    restore.complete(await SharedPreferences.getInstance());
    await settle();
    expect(app.read(adCountProvider), 4);
    expect(count.recordStart(4), isNull);
    await settle();
    final next = launch();
    await settle();
    expect(next.read(adCountProvider), 5);
  });

  test('저장 응답을 기다리지 않고 실패 뒤에도 순서대로 최신 값을 저장한다', () async {
    final storage = _DelayedPreferences();
    final app = launch(open: () async => storage);
    final count = app.read(adCountProvider.notifier);
    await settle();
    count.recordStart(1);
    count.recordStart(2);
    expect(count.recordStart(3), isNull);
    count.recordImpression(3);
    expect(app.read(adCountProvider), 0);
    await settle();
    expect(storage.writes, hasLength(1));
    storage.firstWrite.complete(true);
    await settle();
    expect(storage.writes, hasLength(4));
    expect(storage.writes.last, contains('"starts":0'));
    expect(
      storage.writes.last,
      contains(now.microsecondsSinceEpoch.toString()),
    );
  });
}
