import 'dart:ui'
    show ViewFocusDirection, ViewFocusEvent, ViewFocusState;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/mini_game/reaction/reaction_rate_screen.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_measurement.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_view_model.dart';

final _pad = find.byKey(const Key('reaction-pad'));
final _provider = reactionViewModelProvider;

Future<ProviderContainer> _mount(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
  addTearDown(tester.view.reset);
  final app = ProviderContainer();
  addTearDown(app.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: app,
      child: MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: const Scaffold(
              body: SafeArea(child: ReactionRateScreen()),
            ),
          ),
        ),
      ),
    ),
  );
  return app;
}

Future<void> _signal(WidgetTester tester) async {
  // 타이머가 끝난 지 1초 이상 지나서야 첫 초록 프레임을 그린다.
  await tester.pump(const Duration(seconds: 5));
  expect(find.text('지금!'), findsOneWidget);
  expect(
    (tester.widget<Container>(_pad).decoration! as BoxDecoration)
        .color,
    Colors.lightGreen,
  );
}

void main() {
  for (final size in [const Size(390, 844), const Size(1133, 744)]) {
    testWidgets('패드 밖 터치는 기록이나 부정 출발로 처리하지 않는다 $size', (
      tester,
    ) async {
      final app = await _mount(tester, size: size);
      await tester.tap(find.text('초록색이 되면 누르세요'));
      await tester.pump();
      expect(app.read(_provider).phase, ReactionPhase.waiting);
      await _signal(tester);
      await tester.pump(const Duration(milliseconds: 218));
      final outside = tester.getCenter(find.text('지금 누르세요!'));
      expect(tester.getRect(_pad).contains(outside), isFalse);
      final hand = await tester.startGesture(outside);
      expect(app.read(_provider).resultList, isEmpty);
      expect(
        app.read(_provider).phase,
        ReactionPhase.waitingForRelease,
      );
      await tester.tap(_pad);
      await hand.up();
      await _signal(tester);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(_pad);
      expect(app.read(_provider).resultList, [120]);
    });
  }

  testWidgets('가로에서 긴 측정 기록을 스크롤해도 패드와 회차 버튼은 고정된다', (tester) async {
    await _mount(tester, size: const Size(800, 600), scale: 2);
    final pad = tester.getRect(_pad);
    final button = tester.getRect(find.byType(OutlinedButton));
    expect(button.bottom, pad.bottom);
    await _signal(tester);
    await tester.pump(const Duration(milliseconds: 218));
    await tester.tap(_pad);
    await tester.pump();
    expect(find.text('1회차 완료'), findsOneWidget);
    expect(find.text('남은 측정 4회'), findsOneWidget);
    final initialTop = tester.getTopLeft(find.text('측정 기록')).dy;
    await tester.ensureVisible(find.text('5회'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('측정 기록')).dy,
      lessThan(initialTop),
    );
    expect(tester.getRect(_pad), pad);
    expect(tester.getRect(find.byType(OutlinedButton)), button);
    expect(find.text('다음 회차').hitTestable(), findsOneWidget);
  });

  testWidgets('신호 프레임 218ms 뒤 접촉을 즉시 기록하고 누른 손과 추가 터치는 다시 세지 않는다', (
    tester,
  ) async {
    final app = await _mount(tester);
    await _signal(tester);
    await tester.pump(const Duration(milliseconds: 218));
    final first = await tester.startGesture(tester.getCenter(_pad));
    expect(app.read(_provider).resultList, [218]);
    final second = await tester.startGesture(tester.getCenter(_pad));
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('218 ms'), findsOneWidget);
    await tester.tap(find.text('다음 회차'));
    await first.up();
    await tester.pump(const Duration(seconds: 5));
    expect(
      app.read(_provider).phase,
      ReactionPhase.waitingForRelease,
    );
    await second.cancel();
    await tester.pump(const Duration(milliseconds: 1999));
    expect(app.read(_provider).phase, ReactionPhase.waiting);
    await _signal(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(_pad);
    await tester.pump();
    await tester.tap(find.text('다음 회차'));
    await tester.pump();
    await tester.tap(_pad);
    await tester.pump();
    expect(find.text('너무 빨리 눌렀어요'), findsOneWidget);
    expect(app.read(_provider).currentStep, 3);
    expect(app.read(_provider).resultList, [218, 50]);
    await tester.tap(find.text('다시 시도'));
    await _signal(tester);
    await tester.pump(const Duration(milliseconds: 51));
    await tester.tap(_pad);
    expect(app.read(_provider).resultList, [218, 50, 51]);
  });

  testWidgets('화면 가림, 앱 비활성화와 포커스 이탈이 현재 시도만 무효화한다', (tester) async {
    final app = await _mount(tester);
    await _signal(tester);
    await tester.pump(const Duration(milliseconds: 308));
    await tester.tap(_pad);
    await tester.pump();
    await tester.tap(find.text('다음 회차'));
    await _signal(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(app.read(_provider).phase, ReactionPhase.paused);
    await tester.tap(find.text('게임 계속하기'));
    await tester.pump();
    expect(app.read(_provider).phase, ReactionPhase.waiting);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.inactive,
    );
    await tester.pump(const Duration(seconds: 5));
    expect(app.read(_provider).phase, ReactionPhase.paused);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await _signal(tester);
    void focus(ViewFocusState state) =>
        tester.binding.handleViewFocusChanged(
          ViewFocusEvent(
            viewId: tester.view.viewId,
            state: state,
            direction: ViewFocusDirection.undefined,
          ),
        );
    focus(ViewFocusState.unfocused);
    await tester.pump(const Duration(seconds: 5));
    expect(app.read(_provider).phase, ReactionPhase.paused);
    focus(ViewFocusState.focused);
    await tester.pump();
    expect(app.read(_provider).phase, ReactionPhase.waiting);
    await _signal(tester);
    final context = tester.element(_pad);
    showDialog<void>(
      context: context,
      builder: (dialog) => const AlertDialog(title: Text('가림')),
    );
    await tester.pumpAndSettle();
    expect(app.read(_provider).phase, ReactionPhase.paused);
    Navigator.pop(context);
    await tester.pumpAndSettle();
    expect(app.read(_provider).phase, ReactionPhase.waiting);
    expect(app.read(_provider).resultList, [308]);
    expect(app.read(_provider).currentStep, 2);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: const SizedBox.shrink(),
      ),
    );
    await tester.pump(const Duration(seconds: 5));
    expect(app.exists(_provider), isFalse);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.6),
    (const Size(744, 1133), 1.0),
  ]) {
    testWidgets('$size 글자 $scale배에서 진행과 결과를 보고 새 판에서만 기록을 지운다', (
      tester,
    ) async {
      final app = await _mount(tester, size: size, scale: scale);
      final vm = app.read(_provider.notifier);
      final initialPad = tester.getRect(_pad);
      expect(find.text('–').hitTestable(), findsNWidgets(5));
      const micros = [100499, 100499, 100499, 100499, 100505];
      for (final (i, duration) in micros.indexed) {
        await _signal(tester);
        expect(_pad.hitTestable(), findsOneWidget);
        expect(tester.getRect(_pad), initialPad, reason: '회차 $i');
        await tester.pump(Duration(microseconds: duration));
        await tester.tap(_pad);
        await tester.pump();
        if (i < 4) {
          vm.resetScreen();
          expect(app.read(_provider).resultList, hasLength(i + 1));
          await tester.tap(find.text('다음 회차'));
          await tester.pump();
        }
        expect(tester.takeException(), isNull);
      }
      expect(app.read(_provider).resultList, [
        100,
        100,
        100,
        100,
        101,
      ]);
      expect(app.read(_provider).averageMs, 101);
      expect(app.read(_provider).bestMs, 100);
      expect(find.text('다시 한 판').hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text('측정 기록'));
      await tester.pumpAndSettle();
      expect(find.text('측정 기록').hitTestable(), findsOneWidget);
      vm.resetScreen();
      await tester.pump();
      expect(app.read(_provider).resultList, isEmpty);
      expect(app.read(_provider).phase, ReactionPhase.waiting);
      expect(find.text('1/5 회'), findsOneWidget);
      await _signal(tester);
      await tester.tap(_pad);
      expect(tester.takeException(), isNull);
    });
  }
}
