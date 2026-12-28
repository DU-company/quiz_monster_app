import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_screen.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_sound.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/throw/widgets/throw_painter.dart';

class _Random extends Fake implements Random {
  _Random(this.values);

  final List<int> values;
  int calls = 0;

  @override
  int nextInt(int max) => values[calls++];
}

Future<ProviderContainer> _mount(
  WidgetTester tester,
  Widget screen,
  _Random random, {
  bool reduceMotion = false,
  void Function(ThrowGame game, Duration offset)? onPlay,
  VoidCallback? onStop,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final app = ProviderContainer(
    overrides: [
      throwRandomProvider.overrideWithValue(random),
      throwSoundProvider.overrideWith(
        (ref, game) => (
          play: (offset) => onPlay?.call(game, offset),
          stop: () => onStop?.call(),
        ),
      ),
    ],
  );
  addTearDown(app.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: app,
      child: MaterialApp(
        theme: app.read(themeProvider),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  return app;
}

ThrowPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<ThrowPainter>()
    .single;

void main() {
  final dice = throwViewModelProvider(ThrowGame.dice);

  for (final screen in [const DiceScreen(), const YutScreen()]) {
    testWidgets(
      '${screen.runtimeType} 가로 결과 제목은 던진 후에만 오른쪽 상단에 표시한다',
      (tester) async {
        final isDice = screen is DiceScreen;
        await _mount(tester, screen, _Random([0, 1, 0, 0]));
        tester.view.physicalSize = const Size(1133, 744);
        await tester.pump();
        final divider = tester.getRect(find.byType(VerticalDivider));
        final label = find.text(isDice ? '합계' : '던진 결과');
        final button = find.text(isDice ? '굴리기' : '던지기');
        final position = tester.getRect(button);
        expect(label, findsNothing);
        await tester.tap(button);
        await tester.pump();
        expect(label, findsNothing);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(label).dy, divider.top);
        expect(tester.getRect(button), position);
        if (isDice) {
          expect(
            tester.getCenter(find.text('주사위 개수')).dy,
            greaterThan(divider.center.dy),
          );
        }
      },
    );

    testWidgets('${screen.runtimeType} 실행 전·중 안내 없이 정착한 결과만 표시한다', (
      tester,
    ) async {
      final isDice = screen is DiceScreen;
      await _mount(tester, screen, _Random([0, 1, 0, 0]));
      final board = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is ThrowPainter,
      );
      final start = tester.getRect(board);
      final removed = find.textContaining(
        RegExp(
          '^(준비|주사위 2개|윷 4개|주사위를 굴려 보세요|윷을 던져 보세요|굴리는 중|던지는 중|···|윷이나 모가 나오면 한 번 더 던져요)\$',
        ),
      );
      expect(removed, findsNothing);
      await tester.tap(find.text(isDice ? '굴리기' : '던지기'));
      await tester.pump();
      expect(removed, findsNothing);
      await tester.pumpAndSettle();
      expect(removed, findsNothing);
      expect(tester.getRect(board), start);
      expect(
        find.bySemanticsLabel(isDice ? '1 + 2 = 3' : '도, 한 칸 앞으로'),
        findsOneWidget,
      );
    });
  }

  testWidgets('주사위는 착지 시 한 번만 울리고 중단 후 같은 소리를 다시 내지 않는다', (
    tester,
  ) async {
    final played = <(ThrowGame, Duration)>[];
    var stops = 0;
    await _mount(
      tester,
      const DiceScreen(),
      _Random([0, 1, 2, 3]),
      onPlay: (game, offset) => played.add((game, offset)),
      onStop: () => stops++,
    );
    await tester.tap(find.text('굴리기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 840));
    expect(played, isEmpty);
    await tester.pump(const Duration(milliseconds: 60));
    expect(played, [
      (ThrowGame.dice, const Duration(milliseconds: 20)),
    ]);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    await tester.pump();
    expect(stops, 1);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await tester.pumpAndSettle();
    expect(played, hasLength(1));
    await tester.tap(find.text('굴리기'));
    await tester.pumpAndSettle();
    expect(played, hasLength(2));
  });

  testWidgets('동작 줄이기에서는 윷을 누른 즉시 한 번 재생하고 화면을 닫으면 중지한다', (
    tester,
  ) async {
    final played = <(ThrowGame, Duration)>[];
    var stopped = false;
    await _mount(
      tester,
      const YutScreen(),
      _Random([1, 0, 1, 0]),
      reduceMotion: true,
      onPlay: (game, offset) => played.add((game, offset)),
      onStop: () => stopped = true,
    );
    await tester.tap(find.text('던지기'));
    await tester.pump();
    expect(played, [(ThrowGame.yut, Duration.zero)]);
    await tester.pumpAndSettle();
    expect(played, hasLength(1));
    expect(stopped, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(stopped, isTrue);
  });

  testWidgets('연타와 크기 변경, 앱 중단 후에도 같은 주사위 두 개만 확정한다', (tester) async {
    final random = _Random([4, 2]);
    final app = await _mount(tester, const DiceScreen(), random);
    final result = find.text('5 + 3 = 8', findRichText: true);
    expect(result, findsNothing);
    expect(random.calls, 0);

    await tester.tap(find.text('굴리기'));
    await tester.tap(find.text('굴리기'));
    await tester.pump();
    final rolling = app.read(dice);
    expect(rolling.phase, ThrowPhase.rolling);
    expect(rolling.faces, [5, 3]);
    await tester.tap(find.byTooltip('주사위 늘리기'));
    await tester.pump(const Duration(milliseconds: 400));
    final progress = _painter(tester).animation.value;
    expect(progress, closeTo(400 / 1450, .001));
    tester.view.physicalSize = const Size(320, 640);
    await tester.pump();
    expect(app.read(dice), same(rolling));
    expect(result, findsNothing);

    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 10));
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(app.read(dice), same(rolling));
    expect(result, findsNothing);
    expect(find.text('8'), findsNothing);
    expect(_painter(tester).animation.value, closeTo(progress, .001));
    await tester.pumpAndSettle();
    expect(result, findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(_painter(tester).state, same(app.read(dice)));
    expect(random.calls, 2);
    expect(app.read(dice).phase, ThrowPhase.settled);
    expect(app.read(dice).faces, same(rolling.faces));
  });

  testWidgets('동작 줄이기에서는 120ms에 한 개의 눈을 표시하고 재실행 시 개수를 유지한다', (
    tester,
  ) async {
    final random = _Random([5, 3]);
    final app = await _mount(
      tester,
      const DiceScreen(),
      random,
      reduceMotion: true,
    );
    await tester.tap(find.byTooltip('주사위 줄이기'));
    await tester.pump();
    for (final face in [6, 4]) {
      await tester.tap(find.text('굴리기'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(app.read(dice).phase, ThrowPhase.rolling);
      expect(find.text('나온 눈의 수'), findsNothing);
      expect(_painter(tester).reduced, isTrue);
      // AnimationController가 120ms를 지난 첫 프레임에 완료를 알린다.
      await tester.pump(const Duration(milliseconds: 21));
      expect(app.read(dice).phase, ThrowPhase.settled);
      expect(app.read(dice).faces, [face]);
      expect(find.text('나온 눈의 수'), findsNothing);
      expect(find.text('$face'), findsOneWidget);
    }
    expect(random.calls, 2);
  });

  testWidgets('좁은 화면에서도 주사위 여섯 개의 식과 합계를 표시한다', (tester) async {
    final random = _Random([0, 1, 2, 3, 4, 5]);
    await _mount(tester, const DiceScreen(), random);
    tester.view.physicalSize = const Size(320, 568);
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('주사위 늘리기'));
      await tester.pump();
    }
    expect(find.text('굴리기').hitTestable(), findsOneWidget);
    await tester.tap(find.text('굴리기'));
    await tester.pumpAndSettle();
    expect(
      find.text('1 + 2 + 3 + 4 + 5 + 6 = 21', findRichText: true),
      findsOneWidget,
    );
    expect(random.calls, 6);
  });

  testWidgets('윷은 설정 없이 표식 윷 한 개에만 빽도를 적용한다', (tester) async {
    final random = _Random([1, 0, 0, 0, 0, 1, 0, 0]);
    await _mount(tester, const YutScreen(), random);
    expect(find.byType(Switch), findsNothing);
    expect(find.text('빽도 사용'), findsNothing);
    expect(find.text('주사위 개수'), findsNothing);
    await tester.tap(find.text('던지기'));
    await tester.pump();
    expect(find.text('한 칸 뒤로'), findsNothing);
    await tester.pumpAndSettle();
    expect(_painter(tester).state.faces, [1, 0, 0, 0]);
    expect(find.text('빽도'), findsOneWidget);
    expect(find.text('한 칸 뒤로'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);

    await tester.tap(find.text('던지기'));
    await tester.pumpAndSettle();
    expect(_painter(tester).state.faces, [0, 1, 0, 0]);
    expect(find.text('한 칸 뒤로'), findsNothing);
    expect(find.text('도'), findsOneWidget);
    expect(find.text('한 칸 앞으로'), findsOneWidget);
    expect(random.calls, 8);
  });

  testWidgets('윷과 모는 한 번 더 안내만 띄우고 직접 눌러야 다시 던진다', (tester) async {
    final random = _Random([1, 1, 1, 1, 0, 0, 0, 0]);
    await _mount(tester, const YutScreen(), random);
    for (final label in ['윷', '모']) {
      await tester.tap(find.text('던지기'));
      await tester.pump();
      expect(find.text('한 번 더 던지세요'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      expect(find.text('한 번 더 던지세요'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(random.calls, label == '윷' ? 4 : 8);
    }
  });

  testWidgets('던지는 중 화면을 닫아도 애니메이션 콜백을 남기지 않는다', (tester) async {
    final random = _Random([1, 2]);
    final app = await _mount(tester, const DiceScreen(), random);
    await tester.tap(find.text('굴리기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: const SizedBox.shrink(),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(app.exists(dice), isFalse);
    expect(random.calls, 2);
  });
}
