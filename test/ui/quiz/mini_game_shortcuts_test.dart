import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/mini_game_shortcuts.dart';

const _assets = ['dice', 'yut', 'wheel', 'balls'];
const _labels = ['주사위', '윷 던지기', '돌림판', '추첨볼'];

Widget _home(
  int count,
  List<int> taps, {
  ScrollController? controller,
  double scale = 1,
  double width = 390,
  List<String> labels = _labels,
}) {
  final items = List.generate(count, (i) {
    return MiniGameShortcut(
      label: i < labels.length ? labels[i] : '게임 ${i + 1}',
      asset: 'assets/icons/mini/${_assets[i % 4]}.svg',
      onTap: () => taps.add(i + 1),
    );
  });
  return ProviderScope(
    child: MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: SizedBox(
            width: width,
            child: CustomScrollView(
              controller: controller,
              slivers: [
                SliverToBoxAdapter(
                  child: MiniGameShortcuts(items: items),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: 1500),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void _expectPage(WidgetTester tester, int page, int total) {
  final indicator = find.bySemanticsLabel('미니게임 페이지');
  expect(tester.getSemantics(indicator).value, '총 $total쪽 중 $page쪽');
  expect(find.text('$page / $total'), findsNothing);
  final dots = find.descendant(
    of: indicator,
    matching: find.byType(DecoratedBox),
  );
  expect(dots, findsNWidgets(total));
  final viewport = tester.getRect(find.byType(PageView));
  final first = tester.getCenter(dots.first);
  final last = tester.getCenter(dots.last);
  expect(first.dy, greaterThan(viewport.bottom));
  expect((first.dx + last.dx) / 2, closeTo(viewport.center.dx, 0.5));
  final colors = ProviderScope.containerOf(
    tester.element(indicator),
    listen: false,
  ).read(themeServiceProvider).color;
  for (var i = 0; i < total; i++) {
    final dot =
        tester.widget<DecoratedBox>(dots.at(i)).decoration
            as BoxDecoration;
    expect(dot.shape, BoxShape.circle);
    expect(
      dot.color,
      i + 1 == page ? colors.primary : isNot(colors.primary),
    );
  }
}

void main() {
  testWidgets('실행 가능한 게임이 없으면 제목과 영역을 숨긴다', (tester) async {
    await tester.pumpWidget(_home(0, []));
    expect(find.text('미니게임'), findsNothing);
    final shortcuts = find.byType(
      MiniGameShortcuts,
      skipOffstage: false,
    );
    expect(tester.getSize(shortcuts).height, 0);
  });

  testWidgets('4개는 한 줄로 표시하고 드래그를 홈에 넘긴다', (tester) async {
    final taps = <int>[];
    final home = ScrollController();
    addTearDown(home.dispose);
    await tester.pumpWidget(_home(4, taps, controller: home));
    expect(find.byType(PageView), findsNothing);
    expect(find.byTooltip('다음 미니게임'), findsNothing);
    expect(find.bySemanticsLabel('미니게임 페이지'), findsNothing);
    for (final label in _labels) {
      expect(find.text(label), findsOneWidget);
      await tester.tap(find.text(label));
    }
    expect(taps, [1, 2, 3, 4]);
    await tester.tap(find.byType(SvgPicture).first);
    expect(taps, [1, 2, 3, 4, 1]);
    await tester.drag(find.text('주사위'), const Offset(0, -65));
    await tester.pumpAndSettle();
    expect(home.offset, greaterThan(0));
    expect(taps, hasLength(5));
  });

  testWidgets('좌우 스와이프로 페이지를 넘기고 양 끝이나 빈칸에서는 게임을 실행하지 않는다', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(_home(5, taps));
    final area = find.byType(PageView);
    expect(find.byTooltip('이전 미니게임'), findsNothing);
    expect(find.byTooltip('다음 미니게임'), findsNothing);
    _expectPage(tester, 1, 2);
    await tester.drag(area, const Offset(220, 0));
    await tester.pumpAndSettle();
    _expectPage(tester, 1, 2);
    await tester.drag(find.text('추첨볼'), const Offset(-220, 0));
    await tester.pumpAndSettle();
    _expectPage(tester, 2, 2);
    await tester.drag(area, const Offset(-220, 0));
    await tester.pumpAndSettle();
    _expectPage(tester, 2, 2);
    await tester.tapAt(tester.getCenter(area));
    expect(taps, isEmpty);
    await tester.tap(find.text('게임 5'));
    expect(taps, [5]);
    await tester.drag(find.text('게임 5'), const Offset(220, 0));
    await tester.pumpAndSettle();
    _expectPage(tester, 1, 2);
    expect(taps, [5]);
  });

  testWidgets('넘기는 중에도 페이지 경계와 카드 사이의 간격이 같다', (tester) async {
    final taps = <int>[];
    Rect tile(String label) =>
        tester.getRect(find.widgetWithText(InkWell, label));
    await tester.pumpWidget(_home(4, taps));
    final first = tile('주사위');
    final last = tile('추첨볼');
    final gap = last.left - tile('돌림판').right;
    expect(gap, greaterThan(0));

    await tester.pumpWidget(_home(7, taps));
    expect(tile('주사위'), first);
    expect(tile('추첨볼'), last);
    final gesture = await tester.startGesture(last.center);
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-110, 0));
    await tester.pump();
    expect(tile('게임 5').left - tile('추첨볼').right, closeTo(gap, 0.01));
    await gesture.moveBy(const Offset(-90, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tile('게임 5').left, closeTo(first.left, 0.01));
    expect(tile('게임 5').width, closeTo(first.width, 0.01));
    expect(taps, isEmpty);
  });

  testWidgets('세로 드래그는 중간 페이지에서도 홈만 스크롤한다', (tester) async {
    final taps = <int>[];
    final home = ScrollController();
    addTearDown(home.dispose);
    await tester.pumpWidget(_home(9, taps, controller: home));
    final area = find.byType(PageView);
    _expectPage(tester, 1, 3);
    await tester.drag(area, const Offset(-220, 0));
    await tester.pumpAndSettle();
    _expectPage(tester, 2, 3);
    expect(home.offset, 0);
    await tester.drag(area, const Offset(0, -65));
    await tester.pumpAndSettle();
    expect(home.offset, greaterThan(0));
    _expectPage(tester, 2, 3);
    final before = home.offset;
    await tester.drag(area, const Offset(0, 65));
    await tester.pumpAndSettle();
    expect(home.offset, lessThan(before));
    await tester.drag(area, const Offset(-220, 0));
    await tester.pumpAndSettle();
    _expectPage(tester, 3, 3);
    expect(taps, isEmpty);
  });

  testWidgets('좁은 화면은 3열이고 마지막 페이지에서 화면을 넓혀도 표시와 카드가 일치한다', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(_home(7, taps, width: 320));
    _expectPage(tester, 1, 3);
    expect(find.byType(SvgPicture).hitTestable(), findsNWidgets(3));
    final pages = find.byType(PageView);
    for (var i = 0; i < 2; i++) {
      await tester.drag(pages, const Offset(-220, 0));
      await tester.pumpAndSettle();
    }
    _expectPage(tester, 3, 3);
    expect(find.text('게임 7').hitTestable(), findsOneWidget);
    await tester.pumpWidget(_home(7, taps));
    await tester.pumpAndSettle();
    _expectPage(tester, 2, 2);
    expect(find.text('게임 7').hitTestable(), findsOneWidget);
    expect(find.text('게임 5').hitTestable(), findsOneWidget);
  });

  for (final width in [320.0, 360.0, 390.0]) {
    testWidgets(
      '폭 $width 에서 열 글자 이름도 14 크기로 두 줄에 표시하고 페이지 높이를 유지한다',
      (tester) async {
        const name = '가나다라마바사아자차';
        final taps = <int>[];
        await tester.pumpWidget(
          _home(5, taps, width: width, labels: [..._labels, name]),
        );
        final pages = find.byType(PageView);
        final viewport = tester.getRect(pages);
        await tester.drag(pages, const Offset(-260, 0));
        await tester.pumpAndSettle();
        expect(tester.getRect(pages), viewport);
        final label = find.text(name);
        expect(tester.widget<Text>(label).style!.fontSize, 14);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: label, matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.size.height, greaterThan(28));
        expect(
          tester.getRect(label).bottom,
          lessThanOrEqualTo(viewport.bottom),
        );
        await tester.tap(label);
        expect(taps, [5]);
      },
    );
  }

  testWidgets('확대 글자에서 이름은 단어 단위로 나누고 접근성 이름은 유지한다', (tester) async {
    const names = ['퀴몬 깨우기', '반응속도', '감각 타이머'];
    final taps = <int>[];
    await tester.pumpWidget(
      _home(7, taps, labels: [..._labels, ...names], scale: 1.6),
    );
    final pages = find.byType(PageView);
    final viewport = tester.getRect(pages);
    await tester.drag(pages, const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(pages), viewport);
    for (final name in names) {
      final label = find.text(name.replaceAll(' ', '\n'));
      expect(tester.widget<Text>(label).semanticsLabel, name);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: label, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(
        tester.getRect(label).bottom,
        lessThanOrEqualTo(viewport.bottom),
      );
      await tester.tap(label);
    }
    expect(taps, [5, 6, 7]);
  });

  testWidgets('두 줄도 넘는 확대 이름은 길게 눌러 전체 이름을 확인한다', (tester) async {
    const name = '가나다라마바사아자차';
    final taps = <int>[];
    await tester.pumpWidget(
      _home(1, taps, width: 320, scale: 2, labels: [name]),
    );
    await tester.longPress(find.text(name));
    await tester.pumpAndSettle();
    expect(find.text(name, findRichText: true), findsNWidgets(2));
    expect(taps, isEmpty);
  });

  testWidgets('좁은 화면의 확대 글자에서도 모든 쪽의 이름을 읽고 바로가기를 누를 수 있다', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(_home(5, taps, width: 320, scale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('윷\n던지기'));
    await tester.drag(find.byType(PageView), const Offset(-220, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('게임 5'));
    expect(taps, [2, 5]);
    expect(tester.takeException(), isNull);
  });
}
