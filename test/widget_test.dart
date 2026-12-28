import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/mini_game_shortcuts.dart';

class _RetryQuizViewModel extends QuizViewModel {
  int retries = 0;

  @override
  PaginationState build() =>
      PaginationError(message: '목록을 불러오지 못했어요.');

  @override
  Future<void> getQuizList() async {
    retries++;
    state = PaginationLoading();
  }
}

void main() {
  testWidgets('목록 오류와 재시도 중에도 홈 헤더와 바로가기를 이용할 수 있다', (tester) async {
    const toast = MethodChannel('PonnamKarthik/fluttertoast');
    final messages = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(toast, (call) async {
      messages.add((call.arguments as Map)['msg'] as String);
      return true;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(toast, null),
    );
    final viewModel = _RetryQuizViewModel();
    var taps = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quizViewModelProvider.overrideWith(() => viewModel),
          bannerAdSdkProvider.overrideWith(
            (ref) => fail('오류·로딩 화면에서 배너를 요청했습니다.'),
          ),
        ],
        child: MaterialApp(
          home: QuizScreen(
            shortcuts: [
              MiniGameShortcut(
                label: '주사위',
                asset: 'assets/icons/mini/dice.svg',
                onTap: () => taps++,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('목록을 불러오지 못했어요.'), findsOneWidget);
    await tester.tap(find.text('주사위'));
    await tester.tap(find.byTooltip('찜한 퀴즈'));
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(messages.single, contains('연결을 확인'));
    await tester.tap(find.text('다시 시도'));
    await tester.pump();

    expect(viewModel.retries, 1);
    await tester.tap(find.byTooltip('찜한 퀴즈'));
    await tester.pump();
    expect(messages, hasLength(2));
    expect(messages.last, contains('불러오는 중'));
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byTooltip('환경설정'), findsOneWidget);
    await tester.tap(find.text('주사위'));
    expect(taps, 2);
    expect(find.text('목록을 불러오지 못했어요.'), findsNothing);
  });
}
