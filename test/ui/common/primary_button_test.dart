import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/responsive/light_theme.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';

void main() {
  final theme = LightTheme();

  Widget screen(PrimaryButton button, {Color? background}) {
    return ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          backgroundColor: background ?? theme.color.canvas,
          body: Center(child: button),
        ),
      ),
    );
  }

  test('03 RED 색상과 한글·숫자 글꼴을 구분한다', () {
    expect(theme.color.primary, const Color(0xFFC5371B));
    expect(theme.color.canvas, Colors.white);
    expect(theme.color.ink, const Color(0xFF161616));
    expect(theme.color.mutedSurface, const Color(0xFFF4F4F2));
    expect(theme.color.divider, const Color(0xFFE8E8E5));
    expect(theme.typo.quizTitle.fontFamily, 'NotoSans');
    expect(theme.typo.quizTitle.color, theme.color.ink);
    expect(theme.typo.quizSubtitle.color, theme.color.subtext);
    expect(theme.typo.number.fontFamily, 'Roboto');
  });

  testWidgets('실행 버튼의 크기와 누름·비활성 상태를 적용한다', (tester) async {
    var presses = 0;
    await tester.pumpWidget(
      screen(PrimaryButton(label: '시작', onPressed: () => presses++)),
    );
    final button = find.byType(OutlinedButton);
    final style = tester.widget<OutlinedButton>(button).style!;
    expect(tester.getSize(button).height, 58);
    expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
    final shape = style.shape!.resolve({}) as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(14));
    expect(style.backgroundColor!.resolve({}), theme.color.primary);
    expect(style.foregroundColor!.resolve({}), Colors.white);
    expect(
      style.overlayColor!.resolve({WidgetState.pressed}),
      isNotNull,
    );
    await tester.tap(button);
    expect(presses, 1);

    await tester.pumpWidget(screen(const PrimaryButton(label: '시작')));
    await tester.pumpAndSettle();
    final disabled = tester.widget<OutlinedButton>(button);
    expect(disabled.onPressed, isNull);
    expect(
      disabled.style!.backgroundColor!.resolve({
        WidgetState.disabled,
      }),
      theme.color.mutedSurface,
    );
    final label = tester.widget<RichText>(find.byType(RichText));
    expect(label.text.style!.color, theme.color.subtext);
  });

  testWidgets('빨간 배경에서 테두리가 보이며 지정한 색과 자식은 유지한다', (tester) async {
    await tester.pumpWidget(
      screen(
        PrimaryButton(label: '다음', onPressed: () {}),
        background: theme.color.primary,
      ),
    );
    final button = find.byType(OutlinedButton);
    ButtonStyle style() =>
        tester.widget<OutlinedButton>(button).style!;
    expect(style().side!.resolve({})!.color, theme.color.onPrimary);

    await tester.pumpWidget(
      screen(
        PrimaryButton(
          label: '새로 고침',
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          borderColor: Colors.grey,
          onPressed: () {},
          child: const Icon(Icons.refresh),
        ),
      ),
    );
    expect(style().backgroundColor!.resolve({}), Colors.white);
    expect(style().foregroundColor!.resolve({}), Colors.black);
    expect(style().side!.resolve({})!.color, Colors.grey);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.bySemanticsLabel('새로 고침'), findsOneWidget);
  });

  testWidgets('좁은 화면에서 글자를 확대하면 버튼도 높아진다', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Center(
              child: SizedBox(
                width: 160,
                child: PrimaryButton(label: '다시 한 판'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(OutlinedButton)).height,
      greaterThan(theme.layout.buttonHeight),
    );
    expect(tester.takeException(), isNull);
  });
}
