import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_view_model.dart';

class _Maximum extends Fake implements Random {
  final _seed = Random(23);
  @override
  int nextInt(int max) => max - 1;
  @override
  double nextDouble() => _seed.nextDouble();
}

const _frame = Duration(milliseconds: 20);
final _field = find.byKey(const ValueKey('fly-field'));
Finder _fly(int id) => find.byKey(ValueKey('fly-$id'));
List<Offset> _positions(WidgetTester tester) =>
    List.generate(18, (id) => tester.getCenter(_fly(id)));

// 이동과 회전을 제외한 날개의 가로 배율만 비교한다.
double wingWidth(WidgetTester tester, int id) {
  final wings = find.byKey(ValueKey('fly-wings-$id'));
  final transform = tester
      .renderObject<RenderBox>(wings)
      .getTransformTo(null);
  return Offset(
    transform.entry(0, 0),
    transform.entry(1, 0),
  ).distance;
}

void main() {
  late ProviderContainer container;
  late int advances;
  late bool revealed;

  setUp(() {
    container = ProviderContainer.test(
      overrides: [flyRandomProvider.overrideWithValue(_Maximum())],
    );
    advances = 0;
    revealed = false;
  });

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    int seconds = 10,
    bool active = true,
    bool reduced = false,
    double scale = 1,
    int round = 1,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(scale),
                disableAnimations: reduced,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 16,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 100),
                    StatefulBuilder(
                      builder: (_, setState) => FlyScreen(
                        key: ValueKey(round),
                        remainingSeconds: seconds,
                        active: active,
                        revealed: revealed,
                        showAnswerPressed: () =>
                            setState(() => revealed = true),
                        isLast: false,
                        onNext: () => advances++,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      duration: _frame,
    );
  }

  void verifyNumbers(WidgetTester tester) {
    final rect = tester.getRect(_field);
    final ordered = _positions(tester)
      ..sort(
        (a, b) => a.dy == b.dy
            ? a.dx.compareTo(b.dx)
            : a.dy.compareTo(b.dy),
      );
    final labels = <Rect>[];
    for (final (index, fly) in ordered.indexed) {
      final text = find.text('${index + 1}');
      expect(text, findsOneWidget);
      final number = tester.getRect(text);
      expect(number.center.dx, closeTo(fly.dx, .001));
      expect(number.center.dy, greaterThan(fly.dy));
      expect(rect.contains(fly), isTrue);
      expect(rect.contains(number.topLeft), isTrue);
      expect(rect.contains(number.bottomRight), isTrue);
      expect(labels.any(number.overlaps), isFalse);
      labels.add(number);
    }
    expect(find.bySemanticsLabel('18 마리'), findsOneWidget);
    expect(find.text('몇 마리?'), findsNothing);
    expect(find.bySemanticsLabel('18'), findsNothing);
  }

  testWidgets('18마리는 SVG를 다시 만들지 않고 움직이며 정답과 다음 문제 요청은 좌표를 보존한다', (
    tester,
  ) async {
    await show(tester);
    await tester.pump();
    expect(find.byType(SvgPicture), findsNWidgets(36));
    final sprite = tester.widget(_fly(0));
    final firstBeat = wingWidth(tester, 0);
    expect(wingWidth(tester, 1), isNot(closeTo(firstBeat, .001)));
    final start = _positions(tester);
    await tester.pump(_frame);
    expect(tester.widget(_fly(0)), same(sprite));
    final beat = wingWidth(tester, 0);
    expect(beat, isNot(closeTo(firstBeat, .001)));
    expect(_positions(tester), isNot(start));
    expect(find.text('다음 문제'), findsNothing);
    expect(find.text('몇 마리?'), findsOneWidget);
    expect(find.text('18 마리'), findsNothing);
    final board = tester.getRect(_field);

    final last = _positions(tester);
    await tester.tap(find.text('정답 확인'));
    await tester.pump(_frame);
    expect(tester.getRect(_field), board);
    expect(_positions(tester), last);
    verifyNumbers(tester);

    await tester.tap(find.text('다음 문제'));
    await tester.pump(const Duration(seconds: 2));
    expect(advances, 1);
    expect(wingWidth(tester, 0), closeTo(beat, .001));
    expect(_positions(tester), last);

    revealed = false;
    await show(tester, round: 2);
    expect(find.text('몇 마리?'), findsOneWidget);
    expect(find.text('정답 확인'), findsOneWidget);
    expect(_positions(tester), isNot(last));
  });

  testWidgets('화면 가림과 동작 줄이기 동안 멈추고 복귀 시 밀린 시간을 건너뛴다', (
    tester,
  ) async {
    await show(tester);
    await tester.pump(_frame);
    for (final reduced in [false, true]) {
      final last = _positions(tester);
      final beat = wingWidth(tester, 0);
      await show(tester, active: reduced, reduced: reduced);
      await tester.pump(const Duration(seconds: 10));
      expect(_positions(tester), last);
      expect(wingWidth(tester, 0), closeTo(beat, .001));
      await show(tester);
      expect(wingWidth(tester, 0), closeTo(beat, .001));
      expect(_positions(tester), last);
      await tester.pump(_frame);
      expect(_positions(tester), isNot(last));
    }
  });

  testWidgets('만료 시 직전 프레임을 고정하고 정답 확인까지 번호와 총수를 감춘다', (
    tester,
  ) async {
    await show(tester);
    await tester.pump(_frame);
    final last = _positions(tester);
    final beat = wingWidth(tester, 0);
    await show(tester, seconds: 0);
    await tester.pump(const Duration(seconds: 3));
    expect(_positions(tester), last);
    expect(wingWidth(tester, 0), closeTo(beat, .001));
    expect(find.text('시간 종료'), findsOneWidget);
    expect(find.text('18 마리'), findsNothing);
    expect(find.text('1'), findsNothing);
    await tester.tap(find.text('정답 확인'));
    await tester.pump(_frame);
    expect(_positions(tester), last);
    verifyNumbers(tester);
  });

  testWidgets('가로에서 정답을 공개해도 결과는 위에, 버튼은 게임판 아래쪽에 유지한다', (
    tester,
  ) async {
    await show(
      tester,
      size: const Size(800, 600),
      scale: 2,
      reduced: true,
    );
    final divider = tester.getRect(find.byType(VerticalDivider));
    final button = tester.getRect(find.byType(OutlinedButton));
    expect(button.bottom, divider.bottom);
    expect(
      tester.getCenter(find.text('몇 마리?')).dy,
      lessThan(divider.center.dy),
    );
    await tester.tap(find.text('정답 확인'));
    await tester.pump(_frame);
    expect(tester.getRect(find.byType(OutlinedButton)), button);
    expect(
      tester.getCenter(find.text('18 마리')).dy,
      lessThan(divider.center.dy),
    );
    expect(find.text('다음 문제').hitTestable(), findsOneWidget);
  });

  testWidgets('작은 화면·큰 글자·태블릿에서 같은 개체를 유지하고 번호와 버튼을 가리지 않는다', (
    tester,
  ) async {
    const phone = Size(320, 568);
    const tablet = Size(834, 1194);
    await show(tester, size: phone, scale: 2, reduced: true);
    final start = _positions(tester);
    await tester.tap(find.text('정답 확인'));
    await tester.pump(_frame);
    expect(_positions(tester), start);
    verifyNumbers(tester);
    for (final size in [tablet, phone]) {
      await show(tester, size: size, scale: 2, reduced: true);
      verifyNumbers(tester);
      final button = tester.getRect(find.byType(OutlinedButton));
      expect(button.top, greaterThan(tester.getRect(_field).bottom));
      expect(button.bottom, lessThan(size.height));
      expect(tester.takeException(), isNull);
    }
    final restored = _positions(tester);
    for (final (id, point) in start.indexed) {
      expect((restored[id] - point).distance, lessThan(.001));
    }
  });
}
