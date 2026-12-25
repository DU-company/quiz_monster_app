import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/responsive/light_theme.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/detail_app_bar.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/widgets/reaction_app_bar.dart';
import 'package:quiz_monster/ui/quiz/result/result_summary.dart';

void main() {
  testWidgets('게임과 결과는 왼쪽 뒤로가기와 가운데 제목을 공유하고 원래 콜백을 호출한다', (
    tester,
  ) async {
    final controller = AnimationController(vsync: tester);
    addTearDown(controller.dispose);
    final colors = LightTheme().color;
    var calls = 0;
    void onBack() => calls++;

    Future<void> check(
      Widget header,
      String title,
      Color background,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(width: 320, child: header),
              ),
            ),
          ),
        ),
      );
      final bar = find.byType(AppBar);
      final back = find.byIcon(Icons.arrow_back_ios_new_rounded);
      final center = tester.getCenter(bar).dx;
      expect(tester.getCenter(back).dx, lessThan(center));
      expect(
        tester.getCenter(find.text(title)).dx,
        closeTo(center, 0.5),
      );
      expect(tester.widget<AppBar>(bar).backgroundColor, background);
      final before = calls;
      await tester.tap(back);
      expect(calls, before + 1);
    }

    await check(
      DetailAppBar(
        title: '국기 퀴즈',
        itemLength: 10,
        currentIndex: 0,
        animationController: controller,
        remainingSeconds: 5,
        onBackPressed: onBack,
      ),
      '국기 퀴즈',
      colors.canvas,
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await check(
      ReactionAppBar(title: '반응속도', onTapBack: onBack, step: 2),
      '반응속도',
      colors.canvas,
    );
    expect(find.text('2/5 회'), findsOneWidget);
    await check(
      ResultHeader(
        title: '국기 퀴즈',
        score: const Text('5 문제'),
        details: const SizedBox.shrink(),
        onClose: onBack,
      ),
      '게임 결과',
      colors.primary,
    );
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).color,
      colors.onPrimary,
    );
    expect(tester.takeException(), isNull);
  });
}
