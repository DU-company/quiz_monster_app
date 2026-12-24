import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/mini_game_shortcuts.dart';

const _assets = ['dice', 'yut', 'wheel', 'balls'];
const _labels = ['주사위', '윷 던지기', '돌림판', '추첨볼'];

Widget _home(
  int count,
  List<int> taps, {
  ScrollController? controller,
  double scale = 1,
}) {
  final items = List.generate(count, (i) {
    return MiniGameShortcut(
      label: i < 4 ? _labels[i] : '게임 ${i + 1}',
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
            width: 320,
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
    expect(find.text('1 / 1'), findsNothing);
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

  testWidgets('5개는 쪽수와 버튼을 표시하고 마지막 쪽의 빈칸은 동작하지 않는다', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(_home(5, taps));
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('이전 미니게임'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('다음 미니게임'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('다음 미니게임'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    expect(taps, isEmpty);
    await tester.tap(find.text('게임 5'));
    expect(taps, [5]);
    await tester.tap(find.byTooltip('이전 미니게임'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('9개는 세로로 세 쪽을 탐색하고 양 끝에서는 홈으로 스크롤한다', (tester) async {
    final taps = <int>[];
    final home = ScrollController();
    addTearDown(home.dispose);
    await tester.pumpWidget(_home(9, taps, controller: home));
    final area = find.byType(PageView);
    expect(find.text('1 / 3'), findsOneWidget);
    for (final next in [2, 3]) {
      await tester.drag(area, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(find.text('$next / 3'), findsOneWidget);
      expect(home.offset, 0);
    }
    await tester.drag(area, const Offset(0, -65));
    await tester.pumpAndSettle();
    expect(home.offset, greaterThan(0));
    expect(find.text('3 / 3'), findsOneWidget);
    for (final previous in [2, 1]) {
      await tester.drag(area, const Offset(0, 80));
      await tester.pumpAndSettle();
      expect(find.text('$previous / 3'), findsOneWidget);
    }
    final before = home.offset;
    await tester.drag(area, const Offset(0, 65));
    await tester.pumpAndSettle();
    expect(home.offset, lessThan(before));
    expect(taps, isEmpty);
  });

  testWidgets('좁은 화면의 확대 글자에서도 모든 쪽의 이름을 읽고 바로가기를 누를 수 있다', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(_home(5, taps, scale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('윷 던지기'));
    await tester.tap(find.byTooltip('다음 미니게임'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('게임 5'));
    expect(taps, [2, 5]);
    expect(tester.takeException(), isNull);
  });
}
