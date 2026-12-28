import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_detail_entity.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_params.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/quiz_detail_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/detail_timer_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/image_load_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_card.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/timer_widget.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;
import 'controlled_quiz_image.dart';

class _Data extends Fake implements QuizDataSource {
  final response = Completer<List<QuizDetailEntity>>();

  @override
  Future<List<QuizDetailEntity>> fetchQuizDetails(
    PaginationParams params,
  ) => response.future;

  void respond(int count) {
    response.complete(
      List.generate(
        count,
        (i) => QuizDetailEntity(
          id: 'id-$i',
          level: i % 3 + 1,
          imgUrl: '$i',
          question: '문항 $i',
          answer: '정답 $i',
        ),
      ),
    );
  }
}

class _Start extends InterstitialAdViewModel {
  @override
  InterstitialStatus build() => InterstitialStatus.idle;
  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) => onContinue();
}

void main() {
  const loading = '이미지를 불러오는 중이에요';
  const failed = '이미지를 불러오지 못했어요. 다음 문제로 넘어가 주세요.';
  const lastFailed = '마지막 문제의 이미지를 불러오지 못했어요.';
  const second = Duration(seconds: 1);
  late ProviderContainer app;
  late _Data data;
  late List<ControlledQuizImage> images;
  late List<String> events;
  late FakeStatisticsSource starts;
  late ui.Image frame;
  late ui.Image landscape;
  late ui.Image portrait;
  late List<Duration> offsets;
  late int warnings;
  late int stops;
  setUpAll(() async {
    frame = await createTestImage();
    landscape = await createTestImage(width: 600, height: 400);
    portrait = await createTestImage(width: 240, height: 400);
  });
  tearDownAll(() {
    frame.dispose();
    landscape.dispose();
    portrait.dispose();
  });

  Future<void> mount(
    WidgetTester tester, {
    int seconds = 5,
    int count = 3,
    int? level,
    QuizType type = QuizType.image,
    bool defer = false,
    Duration? limit,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 770);
    addTearDown(tester.view.reset);
    data = _Data();
    starts = FakeStatisticsSource();
    events = [];
    offsets = [];
    warnings = stops = 0;
    images = List.generate(count, (_) => ControlledQuizImage());
    final router = GoRouter(
      initialLocation: '/start',
      routes: [
        GoRoute(
          path: '/start',
          builder: (_, _) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: '/',
          pageBuilder: (_, _) =>
              const NoTransitionPage(child: QuizDetailScreen(1)),
        ),
        GoRoute(
          path: '/result',
          name: ResultScreen.routeName,
          builder: (_, state) =>
              ResultScreen(roundId: state.extra as int?),
        ),
        GoRoute(
          path: '/home',
          name: QuizScreen.routeName,
          builder: (_, _) => const Scaffold(body: Text('테스트 목록')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quizDataSourceProvider.overrideWithValue(data),
          quizStatisticsDataSourceProvider.overrideWithValue(starts),
          interstitialAdViewModelProvider.overrideWith(_Start.new),
          quizImageProvider.overrideWithValue(
            (url) => images[int.parse(url)],
          ),
          warningSoundProvider.overrideWithValue((
            play: (offset) {
              warnings++;
              offsets.add(offset);
            },
            stop: () => stops++,
          )),
          if (limit != null)
            imageWaitLimitProvider.overrideWithValue(limit),
          measurementSessionProvider.overrideWithValue((
            sessionId: 1,
            platform: TargetPlatform.android,
            appVersion: '1',
            experimentGroup: 0,
            write: (event) async =>
                events.add(event['event'] as String),
          )),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    app = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    app.read(selectedQuizProvider.notifier).state = quiz(1, type);
    app.read(levelProvider.notifier).state = level;
    final setting = app.listen(timeViewModelProvider, (_, _) {});
    app.read(timeViewModelProvider.notifier)
      ..onTimeChanged(Duration(seconds: seconds))
      ..onTapStart(() {});
    if (!defer) data.respond(count);
    router.go('/');
    await tester.pump();
    setting.close();
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
  }

  TimerWidget clock(WidgetTester tester) =>
      tester.widget<TimerWidget>(find.byType(TimerWidget));
  int shown() =>
      app.read(quizRoundProvider.notifier).displayedImageCount;
  Future<void> display(WidgetTester tester, int i) async {
    images[i].frames.emit(frame);
    await tester.pump();
    await tester.pump(Duration.zero);
  }

  Future<void> move(
    WidgetTester tester,
    String label, {
    bool twice = false,
  }) async {
    final button = find.bySemanticsLabel(label);
    await tester.tap(button);
    if (twice) await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
  }

  for (final type in [QuizType.question, QuizType.image]) {
    testWidgets('$type 랜덤으로 시작해도 앞뒤 이동에 맞춰 현재 문항 난이도를 표시한다', (
      tester,
    ) async {
      await mount(tester, type: type);
      expect(app.read(levelProvider), isNull);
      for (var i = 0; i < 3; i++) {
        if (i > 0) await move(tester, '다음 문제');
        if (type == QuizType.image) await display(tester, i);
        expect(find.text('Lv.${i + 1}'), findsOneWidget);
      }
      await move(tester, '이전 문제');
      expect(find.text('Lv.2'), findsOneWidget);
      expect(find.text('Lv.3'), findsNothing);
    });

    testWidgets('$type 접근성 이동도 정답을 숨기고 새 문항의 표시 시점부터 시간을 잰다', (
      tester,
    ) async {
      await mount(tester, type: type);
      if (type == QuizType.image) await display(tester, 0);

      Future<void> showPage(int index) async {
        final card = find.byWidgetPredicate(
          (w) => w is QuizDetailCard && w.index == index,
          skipOffstage: false,
        );
        tester.renderObject(card).showOnScreen();
        await tester.pump();
        await tester.pump();
        expect(app.read(currentIndexProvider), index);
        expect(app.read(showAnswerProvider), isFalse);
        expect(find.text('정답 $index'), findsNothing);
      }

      await tester.pump(second);
      await tester.tap(find.text('정답 보기'));
      await tester.pump();
      expect(find.text('정답 0'), findsOneWidget);
      await showPage(1);
      if (type == QuizType.image) {
        await tester.pump(const Duration(seconds: 2));
        expect(clock(tester).remainingSeconds, 5);
        expect(shown(), 1);
        await display(tester, 1);
        expect(shown(), 2);
      }
      await tester.pump(second);
      expect(clock(tester).remainingSeconds, 4);
      await tester.tap(find.text('정답 보기'));
      await tester.pump();
      expect(find.text('정답 1'), findsOneWidget);
      await showPage(0);
      await tester.pump(const Duration(seconds: 6));
      expect(clock(tester).remainingSeconds, 5);
      expect(find.text(failed), findsNothing);
    });

    for (final count in [0, 1, 29, 30]) {
      testWidgets('$type $count문제에서 마지막 도달과 완료를 구분한다', (
        tester,
      ) async {
        await mount(tester, type: type, count: count);
        if (count == 0) {
          expect(find.textContaining('문항이 없습니다'), findsOneWidget);
          expect(find.text('마치기'), findsNothing);
          expect(events, ['game_start_confirmed']);
          return;
        }
        for (var i = 0; i < count; i++) {
          if (type == QuizType.image) await display(tester, i);
          if (i < count - 1) await move(tester, '다음 문제');
        }
        expect(events, [
          'game_start_confirmed',
          'game_playable',
          'last_question_viewed',
        ]);
        await tester.tap(find.text('정답 보기'));
        await tester.pump();
        expect(find.text('정답 ${count - 1}'), findsOneWidget);
        if (count > 1) {
          await move(tester, '이전 문제');
          await move(tester, '다음 문제');
          if (type == QuizType.image) {
            await display(tester, count - 1);
          }
        }
        await tester.pump(const Duration(seconds: 6));
        expect(events, isNot(contains('game_completed')));
        await tester.tap(find.text('마치기'));
        await tester.tap(find.text('마치기'));
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel('표시한 문제 $count개'),
          findsOneWidget,
        );
        expect(find.text('맞추기 · test'), findsOneWidget);
        expect(find.text('다시 한 판'), findsOneWidget);
        expect(events, [
          'game_start_confirmed',
          'game_playable',
          'last_question_viewed',
          'game_completed',
          'result_viewed',
        ]);
        await tester.tap(find.text('홈으로'));
        await tester.pumpAndSettle();
        expect(find.text('테스트 목록'), findsOneWidget);
        expect(events, isNot(contains('game_exit')));
        expect(starts.ids, [1]);
      });
    }
  }

  for (final timeout in [false, true]) {
    testWidgets('이미지 재시도는 이전 응답을 무시하고 전체 시간을 한 번만 제공한다 ($timeout)', (
      tester,
    ) async {
      await mount(tester, count: 1, limit: second);
      final stale = tester
          .widget<QuizDetailCard>(find.byType(QuizDetailCard))
          .onImageResult!;
      if (timeout) {
        await tester.pump(second);
      } else {
        images.first.frames.fail();
        await tester.pump();
        await tester.pump();
      }
      expect(find.text(lastFailed), findsOneWidget);
      expect(
        app.read(
          imageLoadProvider((roundId: 1, index: 0, sequence: 1)),
        ),
        timeout ? ImageLoadState.timedOut : ImageLoadState.failed,
      );
      images[0] = ControlledQuizImage();
      await tester.tap(find.text('다시 시도'));
      await tester.tap(find.text('다시 시도'));
      await tester.pump();
      stale(true);
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text(loading), findsOneWidget);
      expect(shown(), 0);
      expect(clock(tester).remainingSeconds, 5);
      expect(warnings, 0);
      await display(tester, 0);
      await tester.pump(second);
      expect(shown(), 1);
      expect(clock(tester).remainingSeconds, 4);
      expect(events, [
        'game_start_confirmed',
        'game_playable',
        'last_question_viewed',
      ]);
      expect(starts.ids, [1]);
    });
  }

  testWidgets('작은 화면에서 정답을 다시 숨겨도 시간이 재개되거나 다음 문제로 넘어가지 않는다', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(
      tester.platformDispatcher.clearTextScaleFactorTestValue,
    );
    await mount(tester, type: QuizType.question, count: 2);
    tester.view.physicalSize = const Size(320, 568);
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    await tester.pump(second);
    expect(find.bySemanticsLabel('전체 2문제 중 1번째'), findsOneWidget);
    expect(find.text('00:04'), findsOneWidget);
    final question = find.text('문항 0');
    final position = tester.getRect(question);
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    expect(find.text('정답 0'), findsOneWidget);
    expect(tester.getRect(question), position);
    await tester.tap(find.text('정답 숨기기'));
    await tester.pump(const Duration(seconds: 6));
    expect(tester.getRect(question), position);
    expect(find.text('정답 0'), findsNothing);
    expect(find.text('00:04'), findsOneWidget);
    expect(app.read(currentIndexProvider), 0);
    await move(tester, '다음 문제');
    expect(find.bySemanticsLabel('전체 2문제 중 2번째'), findsOneWidget);
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    expect(find.text('정답 1'), findsOneWidget);
    expect(find.text('마치기'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final type in [QuizType.image, QuizType.question]) {
    testWidgets('$type 문제 이동 중 정답 버튼은 같은 색을 유지하고 입력만 막는다', (
      tester,
    ) async {
      await mount(tester, type: type);
      if (type == QuizType.image) await display(tester, 0);
      OutlinedButton answer() => tester.widget(
        find.ancestor(
          of: find.text('정답 보기'),
          matching: find.byType(OutlinedButton),
        ),
      );
      final ready = answer();
      expect(ready.enabled, isTrue);
      final fill = ready.style!.backgroundColor!.resolve({});
      final text = ready.style!.foregroundColor!.resolve({});
      void checkLocked() {
        final button = answer();
        expect(button.enabled, isFalse);
        const disabled = {WidgetState.disabled};
        expect(
          button.style!.backgroundColor!.resolve(disabled),
          fill,
        );
        expect(
          button.style!.foregroundColor!.resolve(disabled),
          text,
        );
        expect(app.read(showAnswerProvider), isFalse);
      }

      await tester.tap(find.text('정답 보기'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('다음 문제'));
      await tester.pump();
      checkLocked();
      await tester.tap(find.text('정답 보기'));
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      if (type == QuizType.image) {
        await tester.pump(const Duration(milliseconds: 250));
        checkLocked();
        await display(tester, 1);
      }
      expect(answer().enabled, isTrue);
      expect(app.read(showAnswerProvider), isFalse);
      expect(app.read(currentIndexProvider), 1);
    });
  }

  testWidgets('활성 이동 버튼만 진하게 보이고 시간은 가로 막대 하나로 표시한다', (tester) async {
    await mount(tester, type: QuizType.question);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pump(second);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .value,
      closeTo(.8, .01),
    );
    OutlinedButton arrow(IconData icon) => tester.widget(
      find.ancestor(
        of: find.byIcon(icon),
        matching: find.byType(OutlinedButton),
      ),
    );
    final previous = arrow(Icons.chevron_left_rounded);
    final next = arrow(Icons.chevron_right_rounded);
    expect(previous.enabled, isFalse);
    expect(next.enabled, isTrue);
    final active = next.style!.backgroundColor!.resolve({});
    Color? answerColor(String label) => tester
        .widget<OutlinedButton>(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(OutlinedButton),
          ),
        )
        .style!
        .backgroundColor!
        .resolve({});
    expect(answerColor('정답 보기'), active);
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    expect(answerColor('정답 숨기기'), active);
    final inactive = previous.style!.backgroundColor!.resolve({
      WidgetState.disabled,
    });
    expect(
      active!.computeLuminance(),
      lessThan(inactive!.computeLuminance()),
    );
    await move(tester, '다음 문제');
    expect(
      arrow(
        Icons.chevron_left_rounded,
      ).style!.backgroundColor!.resolve({}),
      active,
    );
  });

  testWidgets('태블릿에서 이미지 비율이 바뀌거나 시간이 끝나고 정답을 열어도 표시 영역이 고정된다', (
    tester,
  ) async {
    await mount(tester, count: 1);
    tester.view.physicalSize = const Size(744, 1133);
    images[0].frames.emit(landscape);
    await tester.pump();
    await tester.pump();
    final photo = find.byType(RawImage);
    final bounds = tester.getRect(photo);
    expect(bounds.size, const Size.square(640));
    expect(tester.widget<RawImage>(photo).fit, BoxFit.contain);
    images[0].frames.emit(portrait);
    await tester.pump();
    expect(tester.getRect(photo), bounds);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('시간 종료'), findsOneWidget);
    expect(tester.getRect(photo), bounds);
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    expect(find.text('정답 0'), findsOneWidget);
    expect(tester.getRect(photo), bounds);
    await tester.tap(find.text('정답 숨기기'));
    await tester.pump();
    expect(tester.getRect(photo), bounds);
    expect(tester.takeException(), isNull);
  });

  testWidgets('중간에 실패한 이미지는 정상 완료 시에도 표시 개수에서 제외한다', (tester) async {
    await mount(tester, limit: second);
    await display(tester, 0);
    await move(tester, '다음 문제');
    await tester.pump(second);
    await move(tester, '다음 문제');
    await display(tester, 2);
    await tester.tap(find.text('마치기'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('표시한 문제 2개'), findsOneWidget);
    expect(
      events.where((e) => e == 'last_question_viewed'),
      hasLength(1),
    );
  });

  testWidgets('3초간 대기한 뒤 표시된 첫 프레임부터 5초를 제공하고 3초 경고는 한 번만 울린다', (
    tester,
  ) async {
    await mount(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(loading), findsOneWidget);
    expect(clock(tester).remainingSeconds, 5);
    expect(clock(tester).animationController.value, 0);
    expect(warnings, 0);
    await tester.tap(find.text('정답 보기'));
    expect(app.read(showAnswerProvider), isFalse);
    expect(events, ['game_start_confirmed']);
    await display(tester, 0);
    expect(clock(tester).remainingSeconds, 5);
    expect(clock(tester).animationController.isAnimating, isTrue);
    expect(events, ['game_start_confirmed', 'game_playable']);
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 4);
    expect(
      clock(tester).animationController.value,
      closeTo(0.2, .01),
    );
    await tester.pump(second);
    expect(warnings, 1);
    await display(tester, 0);
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    expect(find.text('정답 0'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(clock(tester).remainingSeconds, 3);
    expect(clock(tester).animationController.isAnimating, isFalse);
    expect(warnings, 1);
    expect(shown(), 1);
    await move(tester, '다음 문제');
    expect(find.text('정답 0'), findsNothing);
    expect(clock(tester).remainingSeconds, 5);
    expect(clock(tester).animationController.value, 0);
    expect(stops, 1);
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 5);
    await display(tester, 1);
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 4);
    expect(shown(), 2);
    expect(events.where((e) => e == 'game_playable'), hasLength(1));
  });

  testWidgets('첫 이미지가 캐시에 있어도 문항 표시 전에는 시작하지 않고 한 번만 시간을 준다', (
    tester,
  ) async {
    await mount(tester, defer: true);
    final image = images.first;
    final cached = precacheImage(
      image,
      tester.element(find.byType(QuizDetailScreen)),
    );
    image.frames.emit(frame);
    await cached;
    await tester.pump(second);
    expect(imageCache.statusForKey(image).keepAlive, isTrue);
    expect(events, ['game_start_confirmed']);
    expect(warnings, 0);
    data.respond(images.length);
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    expect(find.text(loading), findsNothing);
    expect(shown(), 1);
    expect(clock(tester).remainingSeconds, 5);
    await tester.pump(second);
    tester.view.physicalSize = const Size(400, 800);
    await tester.pump();
    expect(clock(tester).remainingSeconds, 4);
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 3);
    expect(warnings, 1);
    expect(events, ['game_start_confirmed', 'game_playable']);
  });

  testWidgets('4.999초에 표시하면 타임아웃을 취소하고 3초 제한의 경고가 즉시 한 번 울린다', (
    tester,
  ) async {
    await mount(tester, seconds: 3);
    await tester.pump(const Duration(milliseconds: 4999));
    expect(warnings, 0);
    await display(tester, 0);
    expect(warnings, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text(failed), findsNothing);
    expect(clock(tester).remainingSeconds, 3);
    await display(tester, 0);
    expect(warnings, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('시간 종료'), findsOneWidget);
    expect(warnings, 1);
  });

  for (final timeout in [true, false]) {
    testWidgets(
      '이미지 실패(시간 초과 $timeout) 후 늦은 성공을 무시하고 다음 문제 연타는 한 번만 이동한다',
      (tester) async {
        await mount(tester);
        if (timeout) {
          await tester.pump(const Duration(seconds: 5));
        } else {
          images[0].frames.fail();
          await tester.pump();
          await tester.pump(Duration.zero);
        }
        expect(find.text(failed), findsOneWidget);
        expect(find.text('다음 문제'), findsOneWidget);
        await tester.pump(const Duration(seconds: 6));
        if (timeout) await display(tester, 0);
        expect(app.read(currentIndexProvider), 0);
        expect(clock(tester).remainingSeconds, 5);
        expect(clock(tester).animationController.value, 0);
        expect(warnings, 0);
        expect(shown(), 0);
        expect(find.text('시간 종료'), findsNothing);
        expect(events, ['game_start_confirmed']);
        await move(tester, '다음 문제', twice: true);
        expect(app.read(currentIndexProvider), 1);
        expect(find.text(loading), findsOneWidget);
        await display(tester, 1);
        expect(shown(), 1);
        expect(starts.ids, [1]);
        expect(events, ['game_start_confirmed', 'game_playable']);
      },
    );
  }

  testWidgets('미리 로드된 이웃은 활성화 후 시작하며 이전 문제 복습은 정지 상태를 유지한다', (
    tester,
  ) async {
    await mount(tester);
    await display(tester, 1);
    await tester.pump(second);
    expect(shown(), 0);
    expect(clock(tester).remainingSeconds, 5);
    await display(tester, 0);
    await move(tester, '다음 문제');
    expect(shown(), 2);
    expect(clock(tester).animationController.isAnimating, isTrue);
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 4);
    await move(tester, '이전 문제');
    expect(app.read(currentIndexProvider), 0);
    expect(clock(tester).animationController.isAnimating, isFalse);
    await tester.pump(const Duration(seconds: 6));
    expect(clock(tester).remainingSeconds, 5);
    expect(warnings, 0);
    expect(shown(), 2);
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    expect(find.text('정답 0'), findsOneWidget);
  });

  testWidgets('로딩 중 다음과 이전을 누르면 직전 요청의 응답과 만료는 현재 페이지에 영향을 주지 않는다', (
    tester,
  ) async {
    await mount(tester);
    await tester.pump(const Duration(seconds: 4));
    await move(tester, '다음 문제');
    await display(tester, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(shown(), 0);
    expect(find.text(loading), findsOneWidget);
    expect(find.text(failed), findsNothing);
    await move(tester, '이전 문제');
    await display(tester, 1);
    expect(shown(), 1);
    expect(clock(tester).animationController.isAnimating, isFalse);
    await tester.pump(const Duration(seconds: 6));
    expect(warnings, 0);
    expect(find.text(failed), findsNothing);
  });

  for (final count in [1, 2]) {
    testWidgets('마지막 이미지 실패($count문제) 시 앞에서 표시한 이미지가 있으면 완료할 수 있다', (
      tester,
    ) async {
      await mount(tester, count: count, limit: second);
      if (count == 2) {
        await display(tester, 0);
        await move(tester, '다음 문제');
      }
      await tester.pump(second);
      expect(find.text(lastFailed), findsOneWidget);
      expect(find.text('다음 문제'), findsNothing);
      expect(shown(), count - 1);
      expect(app.read(currentIndexProvider), count - 1);
      await tester.tap(find.text(count == 1 ? '목록으로' : '마치기'));
      await tester.pumpAndSettle();
      expect(events, isNot(contains('last_question_viewed')));
      if (count == 1) {
        expect(find.text('테스트 목록'), findsOneWidget);
        expect(events, isNot(contains('game_completed')));
      } else {
        expect(find.bySemanticsLabel('표시한 문제 1개'), findsOneWidget);
        expect(events, [
          'game_start_confirmed',
          'game_playable',
          'game_completed',
          'result_viewed',
        ]);
      }
      expect(starts.ids, [1]);
    });
  }

  for (final size in [const Size(320, 568), const Size(1024, 1366)]) {
    testWidgets('작은 화면과 태블릿에서 실패 버튼과 마지막 목록 이동이 표시된다 $size', (
      tester,
    ) async {
      await mount(tester, count: 2, limit: second);
      tester.view.physicalSize = size;
      await tester.pump();
      await tester.pump(second);
      expect(find.text(failed), findsOneWidget);
      await move(tester, '다음 문제');
      await tester.pump(second);
      expect(find.text(lastFailed), findsOneWidget);
      expect(find.text('목록으로'), findsOneWidget);
      await tester.tap(find.text('목록으로'));
      await tester.pumpAndSettle();
      expect(find.text('테스트 목록'), findsOneWidget);
      expect(shown(), 0);
      expect(events, ['game_start_confirmed', 'game_exit']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('게임 종료를 취소하면 대화상자 뒤에서 도착한 이미지에 전체 제한 시간을 준다', (
    tester,
  ) async {
    await mount(tester, seconds: 3);
    await tester.tap(find.byTooltip('게임 종료'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await display(tester, 0);
    await tester.pump(const Duration(seconds: 7));
    expect(shown(), 0);
    expect(warnings, 0);
    await tester.tap(find.text('게임 계속하기'));
    await tester.pump();
    await tester.pump(Duration.zero);
    expect(shown(), 1);
    expect(warnings, 1);
    expect(clock(tester).remainingSeconds, 3);
  });

  testWidgets('같은 퀴즈의 새 판에서 이전 판의 늦은 표시 콜백을 무시한다', (tester) async {
    await mount(tester, seconds: 3);
    final active = tester
        .widgetList<QuizDetailCard>(find.byType(QuizDetailCard))
        .firstWhere((card) => card.index == 0);
    final stale = active.onImageResult!;
    app
        .read(quizRoundProvider.notifier)
        .start(
          duration: const Duration(seconds: 3),
          onContinue: () {},
        );
    stale(true);
    expect(shown(), 0);
    expect(warnings, 0);
    expect(events, ['game_start_confirmed', 'game_start_confirmed']);
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    await display(tester, 0);
    expect(shown(), 1);
    expect(warnings, 1);
  });

  testWidgets('이미지를 기다리다 종료한 뒤에는 늦은 응답과 경고를 무시한다', (tester) async {
    await mount(tester);
    await tester.tap(find.byTooltip('게임 종료'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('종료하기'));
    await tester.pumpAndSettle();
    await display(tester, 0);
    await tester.pump(const Duration(seconds: 8));
    expect(events, ['game_start_confirmed', 'game_exit']);
    expect(warnings, 0);
    expect(find.text('테스트 목록'), findsOneWidget);
  });

  testWidgets('문항 조회가 늦어도 설정한 8초와 별도의 이미지 대기 한도가 유지된다', (
    tester,
  ) async {
    await mount(tester, seconds: 8, defer: true);
    await tester.pump(const Duration(seconds: 6));
    data.respond(1);
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(seconds: 3));
    expect(clock(tester).remainingSeconds, 8);
    await display(tester, 0);
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 7);
  });

  testWidgets('파리 세기는 선택한 난이도를 다음 문제에서도 유지한다', (tester) async {
    await mount(tester, type: QuizType.fly, count: 0, level: 2);
    expect(find.text('Lv.2'), findsOneWidget);
    await tester.tap(find.text('정답 확인'));
    await tester.pump();
    await tester.tap(find.text('다음 문제'));
    await tester.pump();
    expect(find.text('2 / 5'), findsOneWidget);
    expect(find.text('Lv.2'), findsOneWidget);
  });

  testWidgets('파리 이동과 타이머는 종료 확인·앱 전환 중 함께 멈추고 만료 후에도 정답을 기다린다', (
    tester,
  ) async {
    await mount(tester, type: QuizType.fly, count: 0);
    expect(find.textContaining('Lv.'), findsNothing);
    final fly = find.byKey(const ValueKey('fly-0'));
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 4);
    await tester.tap(find.byTooltip('게임 종료'));
    await tester.pump();
    final paused = tester.getCenter(fly);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 8));
    lifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 3));
    expect(clock(tester).remainingSeconds, 4);
    expect(tester.getCenter(fly), paused);
    await tester.tap(find.text('게임 계속하기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getCenter(fly), isNot(paused));
    await tester.pump(const Duration(milliseconds: 3884));
    expect(clock(tester).remainingSeconds, 0);
    expect(find.text('시간 종료'), findsOneWidget);
    expect(find.text('다음 문제'), findsNothing);
    final expired = tester.getCenter(fly);
    await tester.pump(second);
    await tester.tap(find.text('정답 확인'));
    await tester.pump();
    expect(tester.getCenter(fly), expired);
    expect(find.text('다음 문제'), findsOneWidget);
    expect(starts.ids, [1]);
    expect(events, ['game_start_confirmed', 'game_playable']);
  });

  testWidgets('파리 세기 만료와 정답을 같은 시점에 처리해도 한 번만 공개한다', (tester) async {
    await mount(tester, type: QuizType.fly, count: 0);
    await tester.pump(const Duration(seconds: 5));
    final fly = find.byKey(const ValueKey('fly-0'));
    final stopped = tester.getCenter(fly);
    await tester.tap(find.text('정답 확인'));
    await tester.pump();
    await tester.pump(second);
    expect(tester.getCenter(fly), stopped);
    expect(find.text('다음 문제'), findsOneWidget);
    expect(find.text('정답 확인'), findsNothing);
    expect(starts.ids, [1]);
    expect(events, ['game_start_confirmed', 'game_playable']);
  });

  testWidgets('질문형은 이미지 대기 없이 즉시 흘러가며 다음 문제에서 재시작한다', (tester) async {
    await mount(tester, type: QuizType.question);
    await tester.pump(const Duration(seconds: 2));
    expect(clock(tester).remainingSeconds, 3);
    expect(warnings, 1);
    expect(
      app
          .read(
            detailTimerViewModelProvider((
              roundId: 1,
              waitForImage: false,
            )).notifier,
          )
          .isRunning,
      isTrue,
    );
    await move(tester, '다음 문제');
    expect(clock(tester).remainingSeconds, 5);
    await tester.pump(second);
    expect(clock(tester).remainingSeconds, 4);
    expect(shown(), 0);
  });

  testWidgets(
    '종료 확인 중 화면 크기가 바뀌거나 닫기 위치를 다시 눌러도 계속 멈춰 있다',
    (tester) async {
      await mount(tester, type: QuizType.question);
      final close = tester.getCenter(find.byTooltip('게임 종료'));
      await tester.tapAt(close);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('게임 계속하기'), findsOneWidget);
      await tester.tapAt(close);
      await tester.pump();
      tester.view.physicalSize = const Size(744, 1133);
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('게임 계속하기'), findsOneWidget);
      expect(clock(tester).remainingSeconds, 5);
      await tester.tap(find.text('게임 계속하기'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(clock(tester).remainingSeconds, 4);
    },
    variant: TargetPlatformVariant.mobile(),
  );

  testWidgets('종료창과 앱 비활성이 겹치면 남은 시간과 시간 막대가 멈추고 째깍 소리도 이어진다', (
    tester,
  ) async {
    await mount(tester, type: QuizType.question);
    await tester.pump(const Duration(milliseconds: 2250));
    expect(offsets, [Duration.zero]);
    await tester.tap(find.byTooltip('게임 종료'));
    await tester.pump();
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 8));
    lifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('게임 계속하기'), findsOneWidget);
    expect(clock(tester).remainingSeconds, 3);
    expect(
      clock(tester).animationController.value,
      closeTo(.45, .001),
    );
    expect(warnings, 1);
    expect(stops, 1);
    await tester.tap(find.text('게임 계속하기'));
    await tester.pump();
    expect(offsets.last, const Duration(milliseconds: 250));
    expect(warnings, 2);
    await tester.pump(const Duration(milliseconds: 749));
    expect(clock(tester).remainingSeconds, 3);
    await tester.pump(const Duration(milliseconds: 1));
    expect(clock(tester).remainingSeconds, 2);
    await tester.pump(const Duration(seconds: 2));
    expect(clock(tester).remainingSeconds, 0);
    expect(clock(tester).animationController.value, 1);
    expect(stops, 2);
    expect(warnings, 2);
  });

  testWidgets('로딩 중 백그라운드 시간은 이미지 대기 한도에서 제외한다', (tester) async {
    await mount(tester);
    await tester.pump(const Duration(milliseconds: 1250));
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 9));
    lifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 3749));
    expect(find.text(loading), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text(failed), findsOneWidget);
    expect(clock(tester).remainingSeconds, 5);
    expect(warnings, 0);
  });

  testWidgets('앱이 비활성일 때 도착한 이미지는 복귀한 첫 프레임부터 3초를 모두 제공한다', (
    tester,
  ) async {
    await mount(tester, seconds: 3);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.inactive);
    await display(tester, 0);
    await tester.pump(const Duration(seconds: 7));
    expect(shown(), 0);
    expect(warnings, 0);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(shown(), 1);
    expect(offsets, [Duration.zero]);
    expect(clock(tester).remainingSeconds, 3);
    await tester.pump(const Duration(milliseconds: 2999));
    expect(clock(tester).remainingSeconds, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(clock(tester).remainingSeconds, 0);
    expect(stops, 1);
  });

  testWidgets('표시한 이미지의 타이머는 복귀 후 이어지고 정답을 열어 멈춘 경우 재개하지 않는다', (
    tester,
  ) async {
    await mount(tester);
    await display(tester, 0);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    await tester.pump(second);
    lifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 8));
    expect(warnings, 0);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(clock(tester).remainingSeconds, 4);
    await tester.pump(second);
    expect(warnings, 1);
    await tester.tap(find.text('정답 보기'));
    await tester.pump();
    lifecycle(AppLifecycleState.paused);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 5));
    expect(clock(tester).remainingSeconds, 3);
    expect(clock(tester).animationController.isAnimating, isFalse);
    expect(warnings, 1);
  });

  testWidgets('동작 줄이기 설정에도 시간 막대는 실제 경과 시간을 따른다', (tester) async {
    final platform = tester.binding.platformDispatcher;
    platform.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    await mount(tester, type: QuizType.question);
    await tester.pump(const Duration(milliseconds: 300));
    expect(clock(tester).remainingSeconds, 5);
    expect(
      clock(tester).animationController.value,
      closeTo(.06, .001),
    );
    await tester.pump(const Duration(milliseconds: 2200));
    expect(clock(tester).remainingSeconds, 3);
    expect(
      clock(tester).animationController.value,
      closeTo(.5, .001),
    );
  });

  testWidgets('3초 질문형에서 다음 문제와 만료 시 소리를 중지하고 이전 문제에 시간 초과를 남기지 않는다', (
    tester,
  ) async {
    await mount(tester, type: QuizType.question, seconds: 3);
    expect(warnings, 1);
    await move(tester, '다음 문제');
    expect(warnings, 2);
    expect(stops, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(stops, 2);
    expect(find.text('시간 종료'), findsOneWidget);
    await move(tester, '이전 문제');
    expect(find.text('시간 종료'), findsNothing);
    expect(clock(tester).animationController.value, 0);
    await tester.pump(const Duration(seconds: 4));
    expect(clock(tester).remainingSeconds, 3);
    expect(warnings, 2);
  });

  for (final type in [QuizType.fly, QuizType.reaction]) {
    testWidgets('$type 가로 전환 시 오른쪽 버튼의 바깥 여백은 한 번만 적용한다', (
      tester,
    ) async {
      await mount(tester, type: type, count: 0);
      const size = Size(1133, 744);
      const insets = FakeViewPadding(top: 24, bottom: 20);
      tester.view.physicalSize = size;
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
      await tester.pump();
      final gap = app.read(themeServiceProvider).layout.pagePadding;
      final rect = tester.getRect(find.byType(PrimaryButton));
      expect(rect.right, closeTo(size.width - gap, .5));
      expect(
        rect.bottom,
        closeTo(size.height - insets.bottom - gap, .5),
      );
    });
  }
}
