import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';

void main() {
  const left = SizedBox(key: Key('left'));
  const right = SizedBox(key: Key('right'));
  final leftPane = find.byKey(left.key!);
  final rightPane = find.byKey(right.key!);

  Future<void> mount(
    WidgetTester tester,
    Widget layout, {
    double width = 1040,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: Scaffold(body: layout)),
      ),
    );
  }

  testWidgets('설정 화면은 구분선을 제외한 폭을 균등하게 나눈다', (tester) async {
    await mount(
      tester,
      const SplitLayout(
        padding: EdgeInsets.symmetric(vertical: 24),
        dividerWidth: 32,
        left: left,
        right: right,
      ),
    );
    expect(
      tester.getRect(leftPane),
      const Rect.fromLTWH(0, 24, 504, 552),
    );
    expect(
      tester.getRect(rightPane),
      const Rect.fromLTWH(536, 24, 504, 552),
    );
    expect(find.byType(Scrollable), findsNothing);
  });

  testWidgets('구분선을 생략하고 오른쪽 폭을 직접 정할 수 있다', (tester) async {
    await mount(
      tester,
      SplitLayout(
        padding: EdgeInsets.zero,
        dividerWidth: 0,
        rightWidth: (width) => width / 4,
        left: left,
        right: right,
      ),
    );
    expect(find.byType(VerticalDivider), findsNothing);
    expect(tester.getSize(leftPane).width, 780);
    expect(tester.getSize(rightPane).width, 260);
  });

  testWidgets('자체 스크롤을 쓰는 패널은 폭 34%에 300~400 제한만 적용한다', (
    tester,
  ) async {
    await mount(
      tester,
      const SplitLayout.sidebar(
        scrollRight: false,
        left: left,
        right: right,
      ),
    );
    expect(find.byType(Scrollable), findsNothing);
    for (final (width, expected) in [
      (800.0, 300),
      (1040.0, 340),
      (1366.0, 400),
    ]) {
      tester.view.physicalSize = Size(width, 600);
      await tester.pump();
      expect(tester.getSize(rightPane).width, expected);
      expect(tester.getSize(leftPane).width, width - 80 - expected);
    }
  });

  testWidgets('오른쪽 본문만 스크롤하고 왼쪽 게임판과 하단 조작부를 고정한다', (tester) async {
    const footer = SizedBox(key: Key('footer'), height: 58);
    final action = find.byKey(footer.key!);
    await mount(
      tester,
      const SplitLayout.sidebar(
        left: left,
        right: SizedBox(height: 1000, child: right),
        rightFooter: footer,
      ),
    );
    final board = tester.getRect(leftPane);
    final button = tester.getRect(action);
    final top = tester.getTopLeft(rightPane).dy;
    expect(button.bottom, board.bottom);
    expect(button.width, tester.getSize(rightPane).width);
    expect(top, board.top);
    await tester.drag(find.byType(Scrollable), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(rightPane).dy, lessThan(top));
    expect(tester.getRect(leftPane), board);
    expect(tester.getRect(action), button);
  });
}
