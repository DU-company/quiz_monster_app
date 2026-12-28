import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/sense_timer_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/view_model/sense_timer_state.dart';
import 'package:quiz_monster/ui/quiz/etc/sense_timer/view_model/sense_timer_view_model.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;

class _SkipAd extends InterstitialAdViewModel {
  @override
  InterstitialStatus build() => InterstitialStatus.idle;

  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) => onContinue();
}

void main() {
  final provider = senseTimerViewModelProvider;
  final pad = find.byKey(const Key('sense-timer-pad'));

  Future<ProviderContainer> mount(
    WidgetTester tester, {
    Size size = const Size(320, 568),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        quizStatisticsDataSourceProvider.overrideWithValue(
          FakeStatisticsSource(),
        ),
        interstitialAdViewModelProvider.overrideWith(_SkipAd.new),
      ],
    );
    addTearDown(container.dispose);
    container.read(selectedQuizProvider.notifier).state = quiz(
      123,
      QuizType.senseTimer,
    );
    container
        .read(quizRoundProvider.notifier)
        .start(
          duration: const Duration(seconds: 7),
          onContinue: () {},
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: SenseTimerScreen()),
        ),
      ),
    );
    return container;
  }

  testWidgets('원본 터치 시각으로 계산하고 동시 터치와 역전된 시각은 제외한다', (tester) async {
    final container = await mount(tester);
    SenseTimerState state() => container.read(provider);
    final start = await tester.createGesture();
    await start.down(
      tester.getCenter(find.text('시작')),
      timeStamp: const Duration(seconds: 10),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(pad);
    await start.up(timeStamp: const Duration(milliseconds: 10300));
    expect(state().measuring, isTrue);
    await tester.pump(const Duration(seconds: 6));
    final stop = await tester.createGesture();
    await stop.down(
      tester.getCenter(pad),
      timeStamp: const Duration(microseconds: 14985678),
    );
    expect(state().records.single.inMicroseconds, 4985678);
    await tester.pump();
    await stop.up(timeStamp: const Duration(seconds: 16));
    expect(state().labels.single, '4.99');
    final vm = container.read(provider.notifier);
    vm.press(state(), timeStamp: const Duration(seconds: 30));
    vm.press(state(), timeStamp: const Duration(seconds: 29));
    expect(state().phase, SenseTimerPhase.interrupted);
    expect(state().step, 2);
    expect(state().records, hasLength(1));
  });

  testWidgets('첫 1초 후에는 물음표만 남고 중단된 회차는 재시도한다', (tester) async {
    final container = await mount(tester);
    SenseTimerState state() => container.read(provider);
    expect(find.text('7초에 멈추기'), findsOneWidget);
    await tester.tap(find.text('시작'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 999));
    expect(find.text('0.99 초', findRichText: true), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('?', findRichText: true), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(pad);
    await tester.pump();
    expect(state().records.single, const Duration(seconds: 1));
    await tester.tap(find.text('다음 회차'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.inactive,
    );
    await tester.pump(const Duration(seconds: 3));
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await tester.pump();
    expect(state().phase, SenseTimerPhase.interrupted);
    expect(state().step, 2);
    await tester.tap(find.text('다시 시도'));
    await tester.pump();
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('게임 계속하기'));
    await tester.pumpAndSettle();
    expect(state().phase, SenseTimerPhase.interrupted);
    expect(state().step, 2);
    expect(state().records, hasLength(1));
    await tester.tap(find.text('다시 시도'));
    await tester.pump(const Duration(seconds: 7));
    await tester.tap(find.text('멈추기'));
    await tester.pump();
    expect(state().records.last, const Duration(seconds: 7));
    expect(state().step, 2);
  });

  testWidgets('다섯 번 측정한 뒤 가장 가까운 기록과 평균 절대 오차를 표시하고 목표를 유지해 재시작한다', (
    tester,
  ) async {
    final container = await mount(tester);
    for (final ms in [6800, 7100, 6930, 7450, 6500]) {
      await tester.tap(pad);
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
      await tester.tap(pad);
      await tester.tap(pad);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final result = container.read(provider);
    expect(result.records, hasLength(5));
    expect(result.bestIndex, 2);
    expect(find.text('6.93 초', findRichText: true), findsOneWidget);
    expect(find.text('평균 오차'), findsOneWidget);
    expect(find.text('0.26초'), findsOneWidget);
    expect(find.text('홈으로'), findsOneWidget);
    await tester.tap(find.text('다시 한 판'));
    await tester.pumpAndSettle();
    expect(container.read(provider).records, isEmpty);
    expect(find.text('7초에 멈추기'), findsOneWidget);
    expect(find.text('시작'), findsOneWidget);
  });

  testWidgets('태블릿 가로 모드는 측정 기록 오른쪽 배치와 하단 버튼을 유지한다', (tester) async {
    await mount(tester, size: const Size(900, 600));
    expect(
      tester.getTopLeft(find.text('측정 기록')).dx,
      greaterThan(tester.getTopRight(pad).dx),
    );
    expect(
      tester.getBottomLeft(find.byType(OutlinedButton)).dy,
      closeTo(tester.getBottomLeft(pad).dy, 1),
    );
  });
}
