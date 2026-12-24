import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/quiz/etc/reaction/view_model/reaction_view_model.dart';

void main() {
  testWidgets('결과 화면에서 다시 시작하면 첫 라운드가 다시 진행된다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProviderScope(
          child: Consumer(
            builder: (context, ref, _) {
              final state = ref.watch(reactionViewModelProvider);
              return Text('${state.currentStep}:${state.isGreen}');
            },
          ),
        ),
      ),
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Consumer)),
    );
    expect(find.text('1:false'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('1:true'), findsOneWidget);

    final viewModel = container.read(
      reactionViewModelProvider.notifier,
    );
    viewModel.onTapCircle();
    expect(
      container.read(reactionViewModelProvider).resultList,
      hasLength(1),
    );

    viewModel.resetScreen();
    await tester.pump();
    expect(find.text('1:false'), findsOneWidget);
    expect(
      container.read(reactionViewModelProvider).resultList,
      isEmpty,
    );

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('1:true'), findsOneWidget);
    expect(
      container.read(reactionViewModelProvider).startTime,
      isNotNull,
    );
  });

  testWidgets('반응 대기와 초록색 이후 측정에서 일시정지 시간을 모두 제외한다', (tester) async {
    final app = ProviderContainer();
    addTearDown(app.dispose);
    final provider = reactionViewModelProvider;
    app.listen(provider, (previous, next) {
      if (previous?.isGreen == false && next.isGreen) {
        // 무작위 대기 길이와 관계없이 초록색으로 바뀐 바로 그 시점에 멈춘다.
        app.read(provider.notifier).setActive(false);
      }
    });
    final vm = app.read(provider.notifier);
    vm.setActive(false);
    await tester.pump(const Duration(seconds: 8));
    expect(app.read(provider).isGreen, isFalse);
    vm.setActive(true);
    await tester.pump(const Duration(seconds: 4));
    expect(app.read(provider).isGreen, isTrue);
    await tester.pump(const Duration(seconds: 10));
    vm.setActive(true);
    await tester.pump(const Duration(milliseconds: 150));
    vm.onTapCircle();
    expect(app.read(provider).resultList.single, 100);
  });
}
