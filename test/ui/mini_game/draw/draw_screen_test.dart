import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_screen.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_sound.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/ball_machine.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_board.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_motion.dart';

class _First extends Fake implements Random {
  int calls = 0;
  @override
  int nextInt(int max) {
    calls++;
    return 0;
  }
}

class _Session {
  _Session() {
    addTearDown(() => container.dispose());
  }

  Future<void> leave(WidgetTester tester, DrawGame game) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.exists(drawViewModelProvider(game)), isFalse);
  }

  final _random = _First();
  final sounds = <(DrawGame, Duration)>[];
  int stops = 0;
  late final container = ProviderContainer(
    overrides: [
      drawRandomProvider.overrideWithValue(_random),
      drawSoundProvider.overrideWith(
        (ref, game) => (
          play: (offset) {
            sounds.add((game, offset));
          },
          stop: () {
            stops++;
          },
        ),
      ),
    ],
  );
  DrawState get balls =>
      container.read(drawViewModelProvider(DrawGame.balls));
  DrawState get wheel =>
      container.read(drawViewModelProvider(DrawGame.wheel));

  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    bool reduced = false,
    bool empty = false,
    double scale = 1,
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: container.read(themeProvider),
          home: screen,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduced,
              textScaler: TextScaler.linear(scale),
            ),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (!empty) {
      final game = screen is WheelScreen
          ? DrawGame.wheel
          : DrawGame.balls;
      container.read(drawViewModelProvider(game).notifier).setEntries(
        [
          '민지',
          '준호',
          '수빈',
          '현우',
          '유나',
          '지훈',
          if (game == DrawGame.balls) ...['지우', '서연'],
        ],
      );
      await tester.pumpAndSettle();
    }
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('세로 모드에서는 명단을 반복하지 않고 수량과 편집을 한 줄에 표시한다', (
    tester,
  ) async {
    final session = _Session();
    for (final (screen, count, edit) in [
      (const WheelScreen(), '항목 6개', '편집'),
      (const BallDrawScreen(), '남은 공 8개', '이름 편집'),
    ]) {
      await session.open(tester, screen, size: const Size(320, 640));
      expect(find.textContaining('민지'), findsNothing);
      expect(
        tester.getCenter(find.text(count)).dy,
        closeTo(tester.getCenter(find.text(edit)).dy, 2),
      );
      await _tap(tester, edit);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('완료'), findsNothing);
      await tester.dragFrom(
        tester.getRect(find.byType(BottomSheet)).topCenter +
            const Offset(0, 10),
        const Offset(0, 380),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    }
  });

  testWidgets('가로 추첨기는 키보드가 열려도 첫 입력과 연속 등록을 유지한다', (tester) async {
    final session = _Session();
    await session.open(
      tester,
      const BallDrawScreen(),
      size: const Size(800, 600),
      empty: true,
    );
    await tester.enterText(find.byType(TextField), '가을');
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.pumpAndSettle();
    expect(find.text('가을'), findsOneWidget);
    expect(find.text('완료').hitTestable(), findsOneWidget);
    expect(
      tester
          .getBottomLeft(find.widgetWithText(OutlinedButton, '완료'))
          .dy,
      tester.getBottomLeft(find.byType(VerticalDivider)).dy - 290,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.enterText(find.byType(TextField), '겨울');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await _tap(tester, '완료');
    expect(find.text('참여자 2명'), findsOneWidget);
    expect(session.balls.entries, ['가을', '겨울']);
    expect(find.text('공 뽑기'), findsOneWidget);
  });

  for (final screen in [
    const WheelScreen(),
    const BallDrawScreen(),
  ]) {
    testWidgets(
      '가로 ${screen.runtimeType} 편집에서 큰 글자·키보드 사용 시에도 입력과 하단 조작이 가능하다',
      (tester) async {
        final session = _Session();
        await session.open(
          tester,
          screen,
          size: const Size(800, 600),
          scale: 2,
          empty: true,
        );
        final field = find.byType(TextField);
        await tester.enterText(field, '겨울');
        tester.view.viewInsets = const FakeViewPadding(bottom: 290);
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(
          TextInputAction.done,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        expect(field.hitTestable(), findsOneWidget);
        final button = find.text(
          screen is WheelScreen ? '돌림판 돌리기' : '완료',
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('태블릿 가로 원판 옆에서 입력하고 회전 중 세로로 바꿔도 한 번만 당첨된다', (
    tester,
  ) async {
    final session = _Session();
    await session.open(
      tester,
      const WheelScreen(),
      size: const Size(1133, 744),
      empty: true,
    );
    expect(
      tester.getRect(find.byType(WheelBoard)).right,
      lessThan(tester.getRect(find.byType(TextField)).left),
    );
    for (final name in ['봄', '여름']) {
      await tester.enterText(find.byType(TextField), name);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    expect(session.wheel.entries, ['봄', '여름']);
    expect(find.text('전체 지우기'), findsNothing);
    await _tap(tester, '비중·순서');
    expect(find.text('모두 ×1'), findsNothing);
    expect(find.byType(ReorderableListView), findsOneWidget);
    await tester.tap(find.text('돌림판 돌리기'));
    await tester.pump();
    tester.view.physicalSize = const Size(744, 1133);
    await tester.pumpAndSettle();
    expect(session.wheel.phase, DrawPhase.settled);
    expect(session.wheel.runId, 1);
    expect(session.wheel.entries, ['봄', '여름']);
    expect(find.text('편집'), findsOneWidget);
  });

  testWidgets('추첨 중 태블릿을 돌려도 내역과 남은 공이 유지되고 가로 패널에서 내역을 확인한다', (
    tester,
  ) async {
    final session = _Session();
    await session.open(
      tester,
      const BallDrawScreen(),
      size: const Size(744, 1133),
    );
    await tester.tap(find.text('공 뽑기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    tester.view.physicalSize = const Size(1133, 744);
    await tester.pumpAndSettle();
    expect(session.balls.history, hasLength(1));
    expect(session.balls.candidates, hasLength(7));
    await _tap(tester, '추첨 내역 1개');
    expect(
      tester.getCenter(find.text('추첨 내역')).dx,
      greaterThan(tester.getCenter(find.byType(BallMachine)).dx),
    );
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(find.text('공 뽑기'), findsOneWidget);
  });

  for (final confirm in [true, false]) {
    testWidgets('추첨 내역 확인창에서 가로에서 세로로 회전해도 초기화 선택을 반영한다 ($confirm)', (
      tester,
    ) async {
      final session = _Session();
      await session.open(
        tester,
        const BallDrawScreen(),
        size: const Size(744, 1133),
        reduced: true,
      );
      await _tap(tester, '공 뽑기');
      final before = session.balls;
      expect(before.history, hasLength(1));
      tester.view.physicalSize = const Size(1133, 744);
      await tester.pumpAndSettle();
      await _tap(tester, '추첨 내역 1개');
      await _tap(tester, '내역 초기화');
      tester.view.physicalSize = const Size(744, 1133);
      await tester.pumpAndSettle();
      await _tap(tester, confirm ? '초기화' : '취소');
      expect(session.balls.entries, before.entries);
      expect(
        session.balls.history,
        confirm ? isEmpty : before.history,
      );
      expect(session.balls.candidates, hasLength(confirm ? 8 : 7));
      expect(
        find.text(confirm ? '남은 공 8개' : '남은 공 7개'),
        findsOneWidget,
      );
    });
  }

  test('돌림판은 이전 각도부터 감속하며 어디서 멈춰도 당첨 칸과 일치한다', () {
    final random = Random(42);
    final durations = <Duration>{};
    for (var n = 2; n <= 8; n++) {
      final slice = 2 * pi / n;
      var last = 0.0;
      var justEntered = false;
      var justShort = false;
      for (var i = 0; i < 300; i++) {
        final winner = i % n;
        final spin = WheelSpin(
          random: random,
          layout: WheelLayout(List.filled(n, 1)),
          winner: winner,
          previousAngle: last,
        );
        durations.add(spin.duration);
        expect(
          spin.duration.inMilliseconds,
          inInclusiveRange(4200, 5800),
        );
        expect(spin.angleAt(0), closeTo(last % (2 * pi), 1e-9));
        final end = spin.angleAt(1);
        expect(end - spin.start, greaterThanOrEqualTo(8 * pi - 1e-9));
        expect(
          spin.angleAt(.5) - spin.start,
          greaterThan(end - spin.angleAt(.5)),
        );
        final fraction = ((end / slice + winner + .5) % n) - .5;
        expect(fraction.abs(), lessThan(.476));
        if (fraction < -.44 &&
            fraction - (end - spin.angleAt(.8)) / slice < -.5) {
          justEntered = true;
        }
        if (fraction > .44) justShort = true;
        last = end;
      }
      expect(justEntered && justShort, isTrue);
    }
    expect(durations.length, greaterThan(100));
  });

  testWidgets('돌림판은 연타·복귀·크기 변경에도 한 번만 돌고 같은 사람이 연속 당첨될 수 있다', (
    tester,
  ) async {
    final session = _Session();
    await session.open(tester, const WheelScreen());
    expect(find.text('중복 제외'), findsNothing);
    expect(find.text('돌림판'), findsOneWidget);
    expect(find.text('누가 먼저 할까요?'), findsNothing);
    await tester.tap(find.text('돌림판 돌리기'));
    await tester.tap(find.text('돌림판 돌리기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('민지'), findsNothing);
    expect(find.text('돌리는 중'), findsNothing);
    await tester.tap(find.text('편집'));
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    final anim = tester
        .widget<WheelBoard>(find.byType(WheelBoard))
        .animation;
    final progress = anim.value;
    final spin = tester
        .widget<WheelBoard>(find.byType(WheelBoard))
        .spin!;
    expect(spin.hitsAt(progress), greaterThan(0));
    expect(session.sounds, [(DrawGame.wheel, Duration.zero)]);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    tester.view.physicalSize = const Size(744, 1133);
    await tester.pump(const Duration(seconds: 4));
    expect(anim.value, progress);
    expect(session.stops, 1);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await tester.pumpAndSettle();
    expect(find.text('민지'), findsOneWidget);
    expect(find.text('당첨 항목'), findsNothing);
    expect(session._random.calls, 1);
    final firstHits = session.sounds.length;
    expect(firstHits, greaterThan(10));
    await _tap(tester, '돌림판 돌리기');
    expect(session._random.calls, 2);
    expect(session.sounds.length, greaterThan(firstHits));
    expect(session.wheel.winnerId, 0);
    expect(find.text('민지'), findsOneWidget);
  });

  Future<void> enter(WidgetTester tester, String value) async {
    await tester.enterText(find.byType(TextField), value);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> dismissSheet(WidgetTester tester) async {
    expect(find.text('완료'), findsNothing);
    final top = tester.getRect(find.byType(BottomSheet)).topCenter;
    await tester.tapAt(top - const Offset(0, 12));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  }

  Future<void> step(WidgetTester tester, String label) async {
    final target = find.byTooltip(label);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> replaceList(
    WidgetTester tester,
    String first,
    String second,
  ) async {
    final chips = tester
        .widgetList<InputChip>(find.byType(InputChip))
        .toList();
    for (final chip in chips) {
      await step(tester, chip.deleteButtonTooltipMessage!);
    }
    await enter(tester, first);
    expect(find.text('취소'), findsNothing);
    expect(find.text('완료'), findsNothing);
    await tester.enterText(find.byType(TextField), second);
    await _tap(tester, '입력');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
    expect(field.controller!.text, isEmpty);
    await dismissSheet(tester);
  }

  testWidgets('한 항목씩 바로 적용하며 입력 오류·칩 수정·삭제·닫기를 처리한다', (tester) async {
    final session = _Session();
    await session.open(tester, const WheelScreen(), reduced: true);
    await _tap(tester, '돌림판 돌리기');
    final original = session.wheel;
    await _tap(tester, '편집');
    await enter(tester, '1234567');
    expect(find.text('6자 이내로 입력해 주세요.'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byType(TextField))
          .controller!
          .text,
      '1234567',
    );
    await enter(tester, ' 사과 ');
    expect(session.wheel.entries.last, '사과');
    expect(session.wheel.winnerId, isNull);
    expect(
      tester
          .widget<TextField>(find.byType(TextField))
          .focusNode!
          .hasFocus,
      isTrue,
    );
    await _tap(tester, '사과');
    await tester.enterText(find.byType(TextField), '배');
    await _tap(tester, '수정');
    expect(session.wheel.entries.last, '배');
    await tester.tap(find.byTooltip('배 삭제'));
    await tester.pumpAndSettle();
    expect(session.wheel.entries, original.entries);
    await dismissSheet(tester);
    expect(session.wheel.winnerId, isNull);
    await _tap(tester, '편집');
    await replaceList(tester, ' 사과 ', '사과');
    expect(session.wheel.winnerId, isNull);
    expect(session.wheel.labels.values, ['사과 1', '사과 2']);
    await _tap(tester, '돌림판 돌리기');
    expect(find.text('사과 1'), findsOneWidget);
  });

  WheelBoard board(WidgetTester tester) =>
      tester.widget<WheelBoard>(find.byType(WheelBoard));

  testWidgets('한 항목부터 조정 탭을 열고 드래그한 순서와 배수를 재진입 후에도 유지한다', (
    tester,
  ) async {
    final session = _Session();
    await session.open(tester, const WheelScreen(), empty: true);
    await _tap(tester, '항목 입력');
    expect(find.text('항목 입력 (6자 이내)'), findsOneWidget);
    await enter(tester, '가');
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, '비중·순서'),
          )
          .onPressed,
      isNotNull,
    );
    await enter(tester, '나');
    await enter(tester, '다');
    await _tap(tester, '가');
    await tester.enterText(find.byType(TextField), '수정중');
    await _tap(tester, '비중·순서');
    await step(tester, '가 배수 늘리기');
    final handles = find.byType(ReorderableDragStartListener);
    expect(handles, findsNWidgets(3));
    final start = tester.getCenter(handles.first);
    final end = tester.getBottomLeft(handles.last);
    await tester.timedDragFrom(
      start,
      Offset(0, end.dy - start.dy),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(board(tester).labels.values, ['나', '다', '가']);
    expect(
      board(tester).layout.sectors.last.sweep,
      closeTo(pi, 1e-8),
    );
    await _tap(tester, '항목 입력');
    expect(board(tester).labels.values, ['나', '다', '가']);
    expect(
      tester
          .widget<TextField>(find.byType(TextField))
          .controller!
          .text,
      '수정중',
    );
    await _tap(tester, '수정');
    await _tap(tester, '비중·순서');
    await dismissSheet(tester);
    expect(session.wheel.entries, ['나', '다', '수정중']);
    expect(session.wheel.multipliers, [1, 1, 2]);
    await session.leave(tester, DrawGame.wheel);
    await session.open(tester, const WheelScreen(), empty: true);
    expect(session.wheel.entries, ['나', '다', '수정중']);
    expect(session.wheel.multipliers, [1, 1, 2]);
    await _tap(tester, '편집');
    await _tap(tester, '비중·순서');
    await tester.timedDragFrom(
      tester.getCenter(handles.last),
      tester.getTopLeft(handles.first) -
          tester.getTopLeft(handles.last),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(board(tester).labels.values, ['수정중', '나', '다']);
    await _tap(tester, '항목 입력');
    await dismissSheet(tester);
    expect(session.wheel.entries, ['수정중', '나', '다']);
    expect(session.wheel.multipliers, [2, 1, 1]);
  });

  for (final game in DrawGame.values) {
    testWidgets('$game 키보드가 열려도 입력란과 마지막 항목을 함께 표시한다', (
      tester,
    ) async {
      final session = _Session();
      final wheel = game == DrawGame.wheel;
      await session.open(
        tester,
        wheel ? const WheelScreen() : const BallDrawScreen(),
        size: const Size(320, 568),
        empty: true,
      );
      await _tap(tester, wheel ? '항목 입력' : '이름 입력');
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      final initial = tester.getRect(field);
      for (var i = 1; i <= 6; i++) {
        await enter(tester, '참가자$i');
        final chip = find.widgetWithText(InputChip, '참가자$i');
        expect(tester.getRect(field), initial);
        expect(field.hitTestable(), findsOneWidget);
        expect(chip.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(chip).top,
          greaterThanOrEqualTo(initial.bottom),
        );
        expect(
          tester.getRect(chip).bottom,
          lessThanOrEqualTo(568 - 250),
        );
      }
      expect(find.text('전체 지우기'), findsNothing);
      if (wheel) {
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await _tap(tester, '비중·순서');
        expect(find.text('모두 ×1'), findsNothing);
      }
    });

    testWidgets('$game 첫 이름부터 시트 위에 표시하고 바깥을 눌러 닫아도 바로 실행한다', (
      tester,
    ) async {
      final session = _Session();
      final wheel = game == DrawGame.wheel;
      final screen = wheel
          ? const WheelScreen()
          : const BallDrawScreen();
      await session.open(tester, screen, empty: true);
      await _tap(tester, wheel ? '항목 입력' : '이름 입력');
      tester.view.viewInsets = const FakeViewPadding(bottom: 330);
      await tester.pumpAndSettle();
      await enter(tester, '민지');
      expect(find.text('취소'), findsNothing);
      expect(find.textContaining('2개 이상'), findsNothing);
      final machine = find.byType(wheel ? WheelBoard : BallMachine);
      final rect = tester.getRect(machine);
      expect(rect.height, greaterThan(100));
      expect(
        rect.bottom,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byType(BottomSheet)).dy,
        ),
      );
      if (wheel) {
        expect(board(tester).labels, {0: '민지'});
        expect(
          board(tester).layout.sectors.single.sweep,
          closeTo(2 * pi, 1e-8),
        );
      } else {
        expect(tester.widget<BallMachine>(machine).labels, {0: '민지'});
        expect(tester.widget<BallMachine>(machine).candidates, [0]);
      }
      await tester.enterText(find.byType(TextField), '초안');
      await tester.tapAt(rect.center);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      await _tap(tester, wheel ? '돌림판 돌리기' : '공 뽑기');
      expect((wheel ? session.wheel : session.balls).winnerId, 0);
      expect(find.text('민지'), findsOneWidget);
      await session.leave(tester, game);
      await session.open(tester, screen, empty: true);
      final state = wheel ? session.wheel : session.balls;
      expect(state.entries, ['민지']);
      expect(state.history, isEmpty);
      expect(state.winnerId, isNull);
    });
  }

  testWidgets('돌림판 재진입 후 배수를 유지하고 마지막 항목까지 개별 삭제한다', (tester) async {
    final first = _Session();
    await first.open(
      tester,
      const WheelScreen(),
      empty: true,
      reduced: true,
    );
    expect(board(tester).layout.sectors, isEmpty);
    expect(board(tester).layout.pegs, isEmpty);
    await _tap(tester, '항목 입력');
    await enter(tester, '사과');
    await enter(tester, '포도');
    await _tap(tester, '비중·순서');
    await step(tester, '사과 배수 늘리기');
    await dismissSheet(tester);
    await _tap(tester, '돌림판 돌리기');
    final spin = board(tester).spin;
    expect(spin, isNotNull);
    await _tap(tester, '편집');
    await _tap(tester, '비중·순서');
    await step(tester, '사과 배수 늘리기');
    expect(
      board(tester).layout.sectors.first.sweep,
      closeTo(1.5 * pi, 1e-8),
    );
    expect(find.text('모두 ×1'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(first.wheel.multipliers, [3, 1]);
    expect(board(tester).spin, isNull);
    expect(first.wheel.winnerId, isNull);
    await first.leave(tester, DrawGame.wheel);
    await first.open(tester, const WheelScreen(), empty: true);
    expect(first.wheel.entries, ['사과', '포도']);
    expect(first.wheel.multipliers, [3, 1]);
    expect(first.wheel.winnerId, isNull);
    await _tap(tester, '편집');
    await step(tester, '포도 삭제');
    expect(first.wheel.multipliers, [3]);
    await step(tester, '사과 삭제');
    await dismissSheet(tester);
    expect(board(tester).layout.sectors, isEmpty);
    await first.leave(tester, DrawGame.wheel);
    await first.open(tester, const WheelScreen(), empty: true);
    expect(find.text('항목 입력'), findsOneWidget);
  });

  testWidgets('빈 추첨기에 입력한 이름은 유지하고 퇴장 후 모든 공을 복원한다', (tester) async {
    final first = _Session();
    await first.open(
      tester,
      const BallDrawScreen(),
      empty: true,
      reduced: true,
    );
    expect(
      tester.widget<BallMachine>(find.byType(BallMachine)).candidates,
      isEmpty,
    );
    await _tap(tester, '이름 입력');
    expect(find.text('이름 입력 (6자 이내)'), findsOneWidget);
    expect(find.text('비중·순서'), findsNothing);
    const name = '퀴즈몬스터짱';
    await replaceList(tester, name, '나');
    await _tap(tester, '공 뽑기');
    expect(first.balls.candidates, [1]);
    expect(
      find.descendant(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.liveRegion == true,
        ),
        matching: find.text(name),
      ),
      findsOneWidget,
    );
    await first.leave(tester, DrawGame.balls);
    await first.open(
      tester,
      const BallDrawScreen(),
      empty: true,
      reduced: true,
    );
    expect(first.balls.entries, [name, '나']);
    expect(first.balls.candidates, [0, 1]);
    await _tap(tester, '공 뽑기');
    await _tap(tester, '이름 편집');
    await step(tester, '$name 삭제');
    expect(first.balls.entries, ['나']);
    await step(tester, '나 삭제');
    await dismissSheet(tester);
    expect(find.text('이름 입력'), findsOneWidget);
    expect(first.balls.history, isEmpty);
  });

  testWidgets('항목 편집과 비중·순서를 분리하고 입력창 없이 배수를 즉시 반영한다', (
    tester,
  ) async {
    final session = _Session();
    await session.open(tester, const WheelScreen(), reduced: true);
    final model = session.container.read(
      drawViewModelProvider(DrawGame.wheel).notifier,
    );
    model.setEntries(['민지', '준호', '수빈', '현우']);
    await tester.pumpAndSettle();
    await _tap(tester, '편집');
    expect(find.byType(InputChip), findsNWidgets(4));
    expect(find.byType(Switch), findsNothing);
    expect(find.text('항목 입력'), findsOneWidget);
    await _tap(tester, '비중·순서');
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('전체 지우기'), findsNothing);
    expect(find.text('25%'), findsNWidgets(4));
    await step(tester, '민지 배수 늘리기');
    expect(find.text('×2'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('40%')).style?.color,
      session.container.read(themeServiceProvider).color.primary,
    );
    expect(
      board(tester).layout.sectors.first.sweep,
      closeTo(.8 * pi, 1e-8),
    );
    expect(
      tester.getBottomLeft(find.byType(WheelBoard)).dy,
      lessThan(tester.getTopLeft(find.byType(BottomSheet)).dy),
    );
    expect(find.text('20%'), findsNWidgets(3));
    expect(session.wheel.multipliers, [2, 1, 1, 1]);
    await dismissSheet(tester);
    expect(find.text('비중·순서'), findsNothing);
    expect(session.wheel.multipliers, [2, 1, 1, 1]);
    await _tap(tester, '돌림판 돌리기');
    expect(session.wheel.multipliers, [2, 1, 1, 1]);
    expect(session.wheel.winnerId, 0);
    await _tap(tester, '편집');
    expect(find.text('항목 입력'), findsOneWidget);
    await _tap(tester, '비중·순서');
    await step(tester, '민지 배수 늘리기');
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('16.7%'), findsNWidgets(3));
    await _tap(tester, '항목 입력');
    expect(find.byType(TextField), findsOneWidget);
    await _tap(tester, '비중·순서');
    expect(find.text('×3'), findsOneWidget);
    await step(tester, '민지 배수 줄이기');
    await step(tester, '민지 배수 줄이기');
    expect(find.text('25%'), findsNWidgets(4));
    await dismissSheet(tester);
    expect(session.wheel.multipliers, [1, 1, 1, 1]);
    expect(session.wheel.winnerId, isNull);
  });

  testWidgets('이름 수정·삭제와 배수 조절이 뒤로 가기에도 유지된다', (tester) async {
    final session = _Session();
    await session.open(tester, const WheelScreen());
    final model = session.container.read(
      drawViewModelProvider(DrawGame.wheel).notifier,
    );
    model.setEntries(['가', '나', '다', '라'], multipliers: [4, 3, 2, 1]);
    await tester.pumpAndSettle();
    await _tap(tester, '편집');
    await _tap(tester, '가');
    await enter(tester, '수정');
    expect(session.wheel.multipliers, [4, 3, 2, 1]);
    await step(tester, '나 삭제');
    expect(session.wheel.multipliers, [4, 2, 1]);
    await enter(tester, '추가');
    expect(session.wheel.multipliers, [4, 2, 1, 1]);
    await _tap(tester, '비중·순서');
    await step(tester, '수정 배수 줄이기');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(session.wheel.multipliers, [3, 2, 1, 1]);
    await session.leave(tester, DrawGame.wheel);
    await session.open(tester, const WheelScreen(), empty: true);
    expect(session.wheel.entries, ['수정', '다', '라', '추가']);
    expect(session.wheel.multipliers, [3, 2, 1, 1]);
  });

  testWidgets('기존 개수 상한을 넘고 확률이 5% 미만이어도 새 이름을 바로 반영한다', (
    tester,
  ) async {
    final session = _Session();
    await session.open(tester, const WheelScreen());
    final model = session.container.read(
      drawViewModelProvider(DrawGame.wheel).notifier,
    );
    model.setEntries(
      List.generate(24, (i) => '가$i'),
      multipliers: [19, ...List.filled(23, 1)],
    );
    await tester.pumpAndSettle();
    await _tap(tester, '편집');
    await enter(tester, '다');
    expect(session.wheel.entries, hasLength(25));
    expect(session.wheel.multipliers.first, 19);
    expect(session.wheel.multipliers.last, 1);
    await tester.flingFrom(
      tester.getTopLeft(find.byType(BottomSheet)) +
          const Offset(90, 20),
      const Offset(0, 450),
      1500,
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(board(tester).labels[24], '다');
  });

  testWidgets('좁은 화면과 큰 글자에서도 8개 항목의 마지막 배수를 조절한다', (tester) async {
    final session = _Session();
    await session.open(
      tester,
      const WheelScreen(),
      size: const Size(320, 568),
      scale: 1.6,
      reduced: true,
    );
    final model = session.container.read(
      drawViewModelProvider(DrawGame.wheel).notifier,
    );
    model.setEntries(List.generate(8, (i) => '테스트항목$i'));
    await tester.pumpAndSettle();
    await _tap(tester, '편집');
    await _tap(tester, '비중·순서');
    final list = find.descendant(
      of: find.byType(ReorderableListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.byTooltip('테스트항목7 배수 늘리기'),
      120,
      scrollable: list,
    );
    await step(tester, '테스트항목7 배수 늘리기');
    await dismissSheet(tester);
    expect(session.wheel.multipliers, [1, 1, 1, 1, 1, 1, 1, 2]);
    await _tap(tester, '돌림판 돌리기');
    expect(session.sounds, [(DrawGame.wheel, Duration.zero)]);
  });

  testWidgets('추첨볼은 복귀 시 같은 시점의 효과음을 이어가고 3.4초에 착지한다', (
    tester,
  ) async {
    final session = _Session();
    await session.open(tester, const BallDrawScreen());
    await tester.tap(find.text('공 뽑기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    await tester.pump(const Duration(seconds: 5));
    expect(session.balls.history, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await tester.pump();
    expect(session.sounds, [
      (DrawGame.balls, Duration.zero),
      (DrawGame.balls, const Duration(milliseconds: 1200)),
    ]);
    await tester.pump(const Duration(milliseconds: 2190));
    expect(session.balls.history, isEmpty);
    final stops = session.stops;
    await tester.pump(const Duration(milliseconds: 11));
    expect(session.balls.history, [0]);
    expect(session.stops, stops);
  });

  testWidgets('작은 화면에서 글자를 키워도 남은 공 수와 추첨 내역이 버튼 위에 보인다', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 20);
    final session = _Session();
    await session.open(
      tester,
      const BallDrawScreen(),
      size: const Size(320, 568),
      scale: 1.6,
      reduced: true,
    );
    session.container
        .read(drawViewModelProvider(DrawGame.balls).notifier)
        .setEntries(List.generate(16, (i) => '참가자${i + 1}'));
    await tester.pumpAndSettle();
    final draw = find.text('공 뽑기');
    final viewport = tester.getRect(find.byType(CustomScrollView));
    void expectVisible(String label) {
      final bounds = tester.getRect(find.text(label));
      expect(bounds.bottom, lessThanOrEqualTo(viewport.bottom));
      expect(bounds.top, greaterThanOrEqualTo(viewport.top));
    }

    expectVisible('남은 공 16개');
    await tester.tap(draw);
    await tester.pumpAndSettle();
    expectVisible('남은 공 15개');
    expectVisible('추첨 내역 1개');
    expect(find.text('추첨 내역 1개').hitTestable(), findsOneWidget);
  });

  testWidgets('두 동명이인의 배출·내역·소진·재시작과 명단 유지를 검증한다', (tester) async {
    final session = _Session();
    await session.open(tester, const BallDrawScreen(), reduced: true);
    await _tap(tester, '이름 편집');
    await replaceList(tester, '민지', '민지');
    expect(find.bySemanticsLabel('참여자 2명, 남은 공 2개'), findsOneWidget);
    expect(find.text('누가 뽑힐까요?'), findsNothing);
    expect(find.textContaining('추첨 내역'), findsNothing);
    expect(find.text('남은 공 2개'), findsOneWidget);
    final board = tester.getRect(find.byType(BallMachine));
    await tester.tap(find.text('공 뽑기'));
    await tester.pump();
    expect(session.balls.history, isEmpty);
    expect(find.byType(Switch), findsNothing);
    expect(find.text('번호 추첨'), findsNothing);
    expect(find.text('공을 섞는 중'), findsNothing);
    expect(find.textContaining('추첨 내역'), findsNothing);
    await tester.pump(const Duration(milliseconds: 130));
    expect(session.balls.history, [0]);
    expect(find.text('민지 1'), findsOneWidget);
    expect(find.text('추첨 결과'), findsNothing);
    expect(find.text('추첨 내역 1개'), findsOneWidget);
    expect(tester.getRect(find.byType(BallMachine)), board);
    expect(find.text('남은 공 1개'), findsOneWidget);
    expect(
      tester.widget<BallMachine>(find.byType(BallMachine)).winnerId,
      0,
    );
    await _tap(tester, '이름 편집');
    await dismissSheet(tester);
    expect(session.balls.history, [0]);
    await _tap(tester, '공 뽑기');
    expect(find.text('민지 2'), findsOneWidget);
    expect(session.balls.history, [0, 1]);
    final before = session.balls;
    await _tap(tester, '추첨 내역 2개');
    expect(find.text('1번째'), findsOneWidget);
    expect(find.text('2번째'), findsOneWidget);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(session.balls, same(before));
    await _tap(tester, '처음부터 다시 뽑기');
    expect(session.balls.history, isEmpty);
    expect(session.balls.candidates, [0, 1]);
    expect(find.textContaining('추첨 내역'), findsNothing);
    expect(session.balls.entries, ['민지', '민지']);
    expect(session._random.calls, 2);
    expect(
      session.sounds,
      List.filled(2, (
        DrawGame.balls,
        const Duration(milliseconds: 3280),
      )),
    );
  });

  testWidgets('추첨볼 명단 변경 시 내역을 즉시 초기화하고 새 공을 추가한다', (tester) async {
    final session = _Session();
    await session.open(tester, const BallDrawScreen());
    await _tap(tester, '공 뽑기');
    await _tap(tester, '이름 편집');
    await enter(tester, '새이름');
    expect(session.balls.history, isEmpty);
    expect(session.balls.entries.last, '새이름');
    expect(
      tester.widget<BallMachine>(find.byType(BallMachine)).candidates,
      hasLength(9),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, '공 뽑기');
    await _tap(tester, '추첨 내역 1개');
    await _tap(tester, '내역 초기화');
    await _tap(tester, '초기화');
    expect(session.balls.history, isEmpty);
    expect(session.balls.entries.last, '새이름');
  });

  testWidgets('뽑힌 공은 매번 제외하고 화면 이탈 시 소리와 상태를 정리한다', (tester) async {
    final session = _Session();
    await session.open(tester, const BallDrawScreen());
    await _tap(tester, '공 뽑기');
    await _tap(tester, '공 뽑기');
    expect(session.balls.history, [0, 1]);
    expect(session.balls.candidates.length, 6);
    await tester.tap(find.text('공 뽑기'));
    await tester.pump();
    final stops = session.stops;
    expect(
      session.sounds,
      List.filled(3, (DrawGame.balls, Duration.zero)),
    );
    await session.leave(tester, DrawGame.balls);
    expect(session.stops, greaterThan(stops));
  });

  for (final screen in [
    const WheelScreen(),
    const BallDrawScreen(),
  ]) {
    testWidgets('작은 화면과 큰 글자·키보드에서도 ${screen.runtimeType} 편집·실행 가능', (
      tester,
    ) async {
      final session = _Session();
      await session.open(
        tester,
        screen,
        empty: true,
        size: const Size(320, 568),
        scale: 1.6,
        reduced: true,
      );
      final wheel = screen is WheelScreen;
      await _tap(tester, wheel ? '항목 입력' : '이름 입력');
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pumpAndSettle();
      await replaceList(tester, '테스트1', '테스트2');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await _tap(tester, wheel ? '돌림판 돌리기' : '공 뽑기');
      expect(find.text('테스트1').hitTestable(), findsOneWidget);
    });
  }
}
