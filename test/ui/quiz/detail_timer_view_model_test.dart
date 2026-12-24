import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/detail_timer_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';

void main() {
  final image = detailTimerViewModelProvider((
    roundId: 1,
    waitForImage: true,
  ));
  final immediate = detailTimerViewModelProvider((
    roundId: 1,
    waitForImage: false,
  ));

  ProviderContainer createApp({int seconds = 5}) {
    final app = ProviderContainer();
    addTearDown(app.dispose);
    app.listen(timeViewModelProvider, (_, _) {});
    app
        .read(timeViewModelProvider.notifier)
        .onTimeChanged(Duration(seconds: seconds));
    return app;
  }

  testWidgets('이미지 대기 후 처음 시작한 시점부터 매초 한 번만 줄어든다', (tester) async {
    final app = createApp();
    final sub = app.listen(image, (_, _) {});
    final timer = app.read(image.notifier);
    await tester.pump(const Duration(seconds: 3));
    expect(timer.isRunning, isFalse);
    expect(sub.read(), 5);

    timer.startTimer();
    await tester.pump(const Duration(milliseconds: 999));
    expect(sub.read(), 5);
    timer.startTimer();
    await tester.pump(const Duration(milliseconds: 1));
    expect(sub.read(), 4);
    await tester.pump(const Duration(seconds: 4));
    expect(sub.read(), 0);
    expect(timer.isRunning, isFalse);
    timer.startTimer();
    await tester.pump(const Duration(seconds: 1));
    expect(sub.read(), 0);
    expect(timer.isRunning, isFalse);
  });

  testWidgets('다음 이미지는 시간만 초기화하고 이전 문제 복습은 정지한다', (tester) async {
    final app = createApp(seconds: 3);
    final sub = app.listen(image, (_, _) {});
    final timer = app.read(image.notifier);
    timer.startTimer();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(timer.resetTimer(), 3);
    await tester.pump(const Duration(seconds: 5));
    expect(sub.read(), 3);
    expect(timer.isRunning, isFalse);

    timer.startTimer();
    await tester.pump(const Duration(seconds: 1));
    timer.stopTimer();
    await tester.pump(const Duration(seconds: 5));
    expect(sub.read(), 2);
    expect(timer.isRunning, isFalse);
  });

  testWidgets('일반 문제는 진입과 재시작 즉시 진행하고 화면 폐기 시 중지한다', (tester) async {
    final app = createApp(seconds: 65);
    final sub = app.listen(immediate, (_, _) {});
    final timer = app.read(immediate.notifier);
    expect(timer.isRunning, isTrue);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(sub.read(), 64);
    expect(timer.restartTimer(), 65);
    await tester.pump(const Duration(milliseconds: 999));
    expect(sub.read(), 65);
    await tester.pump(const Duration(milliseconds: 1));
    expect(sub.read(), 64);
    sub.close();
    await tester.pump(Duration.zero);
    expect(timer.isRunning, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('타이머 호출이 밀리면 경과한 초를 따라잡고 다음 정각에 다시 갱신한다', (
    tester,
  ) async {
    final base = clock;
    var delay = Duration.zero;
    await withClock(Clock(() => base.now().add(delay)), () async {
      final app = createApp();
      final sub = app.listen(immediate, (_, _) {});
      final timer = app.read(immediate.notifier);
      delay = const Duration(milliseconds: 2250);
      await tester.pump(const Duration(seconds: 1));
      expect(sub.read(), 2);
      expect(timer.progress, closeTo(.65, .001));
      await tester.pump(const Duration(milliseconds: 750));
      expect(sub.read(), 1);
      await tester.pump(const Duration(seconds: 1));
      expect(sub.read(), 0);
      expect(timer.isRunning, isFalse);
    });
  });
}
