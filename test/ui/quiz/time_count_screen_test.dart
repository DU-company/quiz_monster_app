import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_detail_entity.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_params.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/quiz_detail_screen.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/time/widgets/countdown_guide.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/quiz_statistics_test.dart'
    show quiz, FakeStatisticsSource;

class _Source extends Fake implements QuizDataSource {
  final response = Completer<List<QuizDetailEntity>>();
  int calls = 0;

  @override
  Future<List<QuizDetailEntity>> fetchQuizDetails(
    PaginationParams params,
  ) {
    calls++;
    return response.future;
  }

  void answer(int count) {
    response.complete(
      List.generate(
        count,
        (i) => QuizDetailEntity(
          id: '$i',
          level: 1,
          imgUrl: 'image',
          question: '비공개 질문',
          answer: '비공개 정답',
        ),
      ),
    );
  }
}

class _Home extends QuizViewModel {
  @override
  PaginationState build() => PaginationSuccess(items: [quiz(1)]);
}

class _Start extends InterstitialAdViewModel {
  int decisions = 0;
  @override
  InterstitialStatus build() => InterstitialStatus.idle;
  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) {
    decisions++;
    onContinue();
  }

  void block() => state = InterstitialStatus.showing;
}

class _Ad extends BannerAd {
  _Ad(AdSize size, BannerAdListener listener)
    : super(
        size: size,
        listener: listener,
        request: const AdRequest(),
        adUnitId: 'test',
      );
  int disposed = 0;
  @override
  Future<void> load() async {}
  @override
  Future<void> dispose() async {
    disposed++;
  }

  void ready() => listener.onAdLoaded!(this);
}

void main() {
  const key = ValueKey('fake banner');
  final banner = find.byKey(key);
  late ProviderContainer app;
  late _Source source;
  late _Start start;
  late GoRouter router;
  late List<_Ad> ads;
  late List<Map<String, Object>> events;
  late int beeps;
  late List<Duration> offsets;
  late int stops;
  late int transitions;

  Future<void> mount(
    WidgetTester tester, {
    QuizType type = QuizType.liar,
    String title = '라이어 게임',
    bool enabled = true,
    bool fail = false,
    bool home = false,
    bool block = false,
    bool validRound = true,
    Size size = const Size(400, 800),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(
      left: 6,
      right: 8,
      top: 24,
      bottom: 20,
    );
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    ads = [];
    events = [];
    offsets = [];
    beeps = stops = transitions = 0;
    source = _Source();
    start = _Start();
    app = ProviderContainer(
      overrides: [
        quizViewModelProvider.overrideWith(_Home.new),
        quizDataSourceProvider.overrideWithValue(source),
        quizStatisticsDataSourceProvider.overrideWithValue(
          FakeStatisticsSource(),
        ),
        interstitialAdViewModelProvider.overrideWith(() => start),
        countdownBeepProvider.overrideWithValue((
          play: (offset) {
            beeps++;
            offsets.add(offset);
          },
          stop: () => stops++,
        )),
        warningSoundProvider.overrideWithValue((
          play: (_) {},
          stop: () {},
        )),
        monetizationSettingsProvider.overrideWithValue(
          AsyncData({
            if (enabled) MonetizationFeature.countdownBanner,
          }),
        ),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.android,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async => events.add(event),
        )),
        bannerAdSdkProvider.overrideWithValue((
          sizeFor: (width, {required large}) async {
            if (!large) return AdSize(width: width, height: 50);
            return AdSize(
              width: width,
              height: size.height >= 750 ? 150 : 112,
            );
          },
          create: (size, listener) {
            if (fail) throw StateError('offline');
            final ad = _Ad(size, listener);
            ads.add(ad);
            return ad;
          },
        )),
        bannerWidgetBuilderProvider.overrideWithValue(
          (ad) => const ColoredBox(key: key, color: Colors.blueGrey),
        ),
      ],
    );
    addTearDown(app.dispose);
    app.read(selectedQuizProvider.notifier).state = QuizModel(
      id: 1,
      title: title,
      subTitle: '',
      desc: '비공개 설명',
      type: type,
      group: QuizGroup.guess,
    );
    app.read(levelProvider.notifier).state = 2;
    if (validRound) {
      app
          .read(quizRoundProvider.notifier)
          .start(
            duration: Duration(
              seconds: type == QuizType.senseTimer ? 5 : 65,
            ),
            passes: 0,
            players: 3,
            liars: 1,
            onContinue: () {},
          );
    }
    if (block) start.block();
    router = GoRouter(
      initialLocation: home ? '/home' : '/count',
      routes: [
        GoRoute(
          path: '/closed',
          builder: (_, _) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: '/home',
          name: QuizScreen.routeName,
          builder: (_, _) => const QuizScreen(),
        ),
        GoRoute(
          path: '/count',
          builder: (_, _) => const TimeCountScreen(),
        ),
        GoRoute(
          path: '/detail/:qid',
          name: QuizDetailScreen.routeName,
          builder: (_, state) => QuizDetailScreen(
            int.parse(state.pathParameters['qid']!),
          ),
        ),
      ],
    );
    router.routerDelegate.addListener(() {
      if (router.state.uri.path == '/detail/1') transitions++;
    });
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(Duration.zero);
  }

  for (final (type, settings, tip) in [
    (
      QuizType.image,
      '난이도 보통   ·   문제당 1분 5초   ·   2문제',
      '사진 보고 정답 맞히기',
    ),
    (
      QuizType.question,
      '난이도 보통   ·   문제당 1분 5초   ·   2문제',
      '질문을 읽고 정답 말하기',
    ),
    (
      QuizType.pass,
      '총 1분 5초   ·   패스 없음   ·   2문제',
      '시간 안에 최대한 많이 맞히기',
    ),
    (QuizType.liar, '참가자 3명   ·   라이어 1명', '자기 차례에만 화면 확인'),
    (QuizType.senseTimer, '목표 5초   ·   측정 5회', '첫 1초를 보고 목표 시간에 멈추기'),
    (QuizType.reaction, '유효 측정 5회', '초록색으로 바뀌는 순간 누르기'),
    (
      QuizType.fly,
      '난이도 보통   ·   문제당 1분 5초   ·   5문제',
      '화면 속 파리 수 세기',
    ),
  ]) {
    testWidgets('$type 판 설정과 팁만 표시하고 문제·정답·역할은 숨긴다', (tester) async {
      await mount(tester, type: type, title: '선택한 퀴즈');
      if (type == QuizType.fly) {
        // 파리 세기는 서버 응답과 관계없이 한 판에 다섯 문제다.
        expect(find.text(settings), findsOneWidget);
      } else {
        expect(find.textContaining(RegExp(r'\d+문제')), findsNothing);
      }
      source.answer(2);
      await tester.pump(Duration.zero);
      expect(find.text('선택한 퀴즈'), findsOneWidget);
      expect(find.text(settings), findsOneWidget);
      expect(find.text(tip), findsOneWidget);
      expect(find.textContaining('비공개'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('난이도 랜덤, 분 단위 시간, 패스 최초 설정과 실제 상한을 반영한다', () {
    QuizRound round(QuizType type) => (
      type: type,
      id: 1,
      quizId: 1,
      level: null,
      entry: GameEntry.home,
      duration: const Duration(minutes: 3),
      passes: 9,
      players: null,
      liars: null,
    );
    expect(
      guideFor(round(QuizType.image), null)?.settings,
      '난이도 랜덤   ·   문제당 3분',
    );
    expect(
      guideFor(round(QuizType.pass), 31)?.settings,
      '총 3분   ·   패스 9회   ·   30문제',
    );
  });

  testWidgets('큰 글자에서도 퀴몬과 카운트다운, 팁, 배너가 겹치지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(
      tester.platformDispatcher.clearTextScaleFactorTestValue,
    );
    await mount(
      tester,
      size: const Size(320, 568),
      type: QuizType.question,
      title: '여러 줄로 표시되는 긴 퀴즈 제목',
    );
    source.answer(12);
    ads.single.ready();
    await tester.pump();
    final colors = app.read(themeServiceProvider).color;
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      colors.primary,
    );
    final eyes = find.byType(SvgPicture);
    final picture = tester.widget<SvgPicture>(eyes);
    expect(
      (picture.bytesLoader as SvgAssetLoader).assetName,
      'assets/img/eyes2.svg',
    );
    expect(picture.excludeFromSemantics, isTrue);
    final settings = find.textContaining('12문제');
    final tip = find.text('질문을 읽고 정답 말하기');
    expect(
      tester.getBottomLeft(settings).dy,
      lessThan(tester.getTopLeft(eyes).dy),
    );
    expect(
      tester.getBottomLeft(tip).dy,
      lessThan(tester.getTopLeft(banner).dy),
    );
    final dial = find.byType(CircularProgressIndicator);
    final bounds = tester.getRect(dial);
    expect(bounds.width, closeTo(bounds.height, .01));
    for (final (label, progress) in [
      ('준비됐나요?', 0.0),
      ('3', 0.0),
      ('2', 1 / 3),
      ('1', 2 / 3),
      ('START!', 1.0),
    ]) {
      final step = find.text(label);
      expect(
        tester.widget<CircularProgressIndicator>(dial).value,
        progress,
      );
      expect(tester.getRect(dial), bounds);
      expect(
        tester.getCenter(step).dx,
        closeTo(bounds.center.dx, .01),
      );
      expect(
        tester.widget<Text>(step).style?.color,
        label == 'START!' ? colors.primary : colors.ink,
      );
      expect(
        tester.getBottomLeft(eyes).dy,
        lessThan(tester.getTopLeft(step).dy),
      );
      expect(
        tester.getBottomLeft(step).dy,
        lessThan(tester.getTopLeft(tip).dy),
      );
      expect(tester.takeException(), isNull);
      if (label != 'START!') {
        await tester.pump(
          Duration(milliseconds: label == '준비됐나요?' ? 1500 : 1000),
        );
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final size in [const Size(320, 568), const Size(1024, 1366)]) {
    testWidgets('$size 긴 제목과 지연된 문항 수·배너에도 숫자와 팁 위치가 고정된다', (
      tester,
    ) async {
      await mount(
        tester,
        size: size,
        type: QuizType.question,
        title: '아주 긴 제목의 퀴즈 ' * 12,
      );
      await tester.pump(const Duration(milliseconds: 1800));
      final dial = tester.getSize(
        find.byType(CircularProgressIndicator),
      );
      expect(dial.width, closeTo(dial.height, .01));
      final center = tester.getCenter(find.text('3'));
      final tip = find.text('질문을 읽고 정답 말하기');
      final tipPosition = tester.getCenter(tip);
      expect(banner, findsNothing);
      source.answer(7);
      ads.single.ready();
      await tester.pump(Duration.zero);
      expect(find.textContaining('7문제'), findsOneWidget);
      expect(tester.getCenter(find.text('3')), center);
      expect(tester.getCenter(tip), tipPosition);
      final rect = tester.getRect(banner);
      expect(rect.left, 6);
      expect(rect.right, size.width - 8);
      expect(rect.bottom, size.height - 20);
      expect(rect.height, size.width > 600 ? 150 : 112);
      expect(rect.top, greaterThan(tester.getBottomLeft(tip).dy));
      expect(tester.takeException(), isNull);
      router.go('/closed');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      expect(beeps, 1);
      expect(transitions, 0);
      expect(ads.single.disposed, 1);
    });
  }

  for (final mode in ['즉시', '지연', '실패', '비활성화', '전환 후 도착']) {
    testWidgets('배너 $mode 시 5.5초에 한 번 이동하고 실제 첫 단계에 도달한다', (
      tester,
    ) async {
      await mount(
        tester,
        fail: mode == '실패',
        enabled: mode != '비활성화',
      );
      source.answer(1);
      if (mode == '즉시') ads.single.ready();
      await tester.pump(const Duration(milliseconds: 1499));
      expect(beeps, 0);
      expect(find.text('준비됐나요?'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(beeps, 1);
      expect(find.text('3'), findsOneWidget);
      if (mode == '지연') ads.single.ready();
      for (final label in ['2', '1', 'START!']) {
        await tester.pump(const Duration(seconds: 1));
        expect(find.text(label), findsOneWidget);
      }
      expect(
        banner,
        ['즉시', '지연'].contains(mode) ? findsOneWidget : findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 999));
      expect(transitions, 0);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(Duration.zero);
      expect(transitions, 1);
      expect(find.byType(QuizDetailScreen), findsOneWidget);
      expect(
        events.where((e) => e['event'] == 'game_playable'),
        hasLength(1),
      );
      expect(banner, findsNothing);
      if (mode == '전환 후 도착') ads.single.ready();
      await tester.pump(const Duration(seconds: 6));
      expect(banner, findsNothing);
      expect(ads.map((ad) => ad.disposed), everyElement(1));
      expect(source.calls, 1);
      expect(start.decisions, 1);
      expect(beeps, 1);
      expect(transitions, 1);
      expect(
        events.where((e) => e['event'] == 'game_playable'),
        hasLength(1),
      );
      if (mode == '비활성화') expect(ads, isEmpty);
      if (mode == '실패') {
        expect(
          events.where((e) => e['event'] == 'ad_load_started'),
          hasLength(3),
        );
      }
    });
  }

  testWidgets('홈에서 준비한 한 개를 카운트다운에서만 표시한다', (tester) async {
    await mount(tester, home: true, size: const Size(520, 860));
    ads.single.ready();
    await tester.pump(Duration.zero);
    expect(banner, findsNothing);
    unawaited(router.push<void>('/closed'));
    await tester.pumpAndSettle();
    expect(ads.single.disposed, 0);
    router.go('/count');
    await tester.pumpAndSettle();
    expect(ads, hasLength(1));
    expect(banner, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('홈이 뒤에 남아 있는 경로에서도 복귀 후 이전 광고를 다시 붙이지 않는다', (
    tester,
  ) async {
    await mount(
      tester,
      home: true,
      size: const Size(520, 860),
      type: QuizType.reaction,
    );
    final first = ads.single;
    first.ready();
    unawaited(router.push<void>('/count'));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.pump(Duration.zero);
    expect(first.disposed, 1);
    expect(ads, hasLength(2));
    expect(banner, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('감각 타이머는 문항 요청 없이 카운트다운에서 설정한 목표로 진입한다', (
    tester,
  ) async {
    await mount(tester, type: QuizType.senseTimer, title: '감각 타이머');
    ads.single.ready();
    await tester.pump(const Duration(milliseconds: 1500));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(transitions, 1);
    expect(source.calls, 0);
    expect(find.text('5초에 멈추기'), findsOneWidget);
    expect(find.byKey(const Key('sense-timer-pad')), findsOneWidget);
    expect(
      events.where((e) => e['event'] == 'game_playable'),
      hasLength(1),
    );
    expect(banner, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('설정이 사라졌거나 전면 광고가 열린 동안에는 배너가 없다', (tester) async {
    await mount(tester, block: true);
    expect(ads, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, validRound: false);
    expect(find.text('퀴즈를 다시 선택해 주세요.'), findsOneWidget);
    expect(ads, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('문항이 비어 있으면 배너와 수량을 숨기고 상세의 복구 경로를 유지한다', (
    tester,
  ) async {
    await mount(tester, type: QuizType.question);
    ads.single.ready();
    source.answer(0);
    await tester.pump(Duration.zero);
    expect(banner, findsNothing);
    expect(find.textContaining(RegExp(r'\d+문제')), findsNothing);
    await tester.pump(const Duration(milliseconds: 5500));
    await tester.pumpAndSettle();
    expect(find.text('목록으로'), findsOneWidget);
    expect(
      events.where((e) => e['event'] == 'game_playable'),
      isEmpty,
    );
  });

  testWidgets('링은 숫자가 바뀌는 경계를 지나 연속으로 차고 숨겨진 시간은 제외한다', (
    tester,
  ) async {
    await mount(tester);
    double progress() => tester
        .widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        )
        .value!;
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(progress(), closeTo(1 / 6, .001));
    await tester.pump(const Duration(milliseconds: 499));
    final before = progress();
    expect(find.text('3'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    expect(find.text('2'), findsOneWidget);
    expect(progress() - before, closeTo(2 / 3000, .0001));
    final paused = progress();
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    await tester.pump(const Duration(seconds: 6));
    expect(progress(), paused);
    tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 499));
    expect(progress(), closeTo(.5, .001));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('START!'), findsOneWidget);
    expect(progress(), 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('준비 중 백그라운드에서는 멈추고 복귀 시 같은 숫자와 효과음 위치에서 계속한다', (
    tester,
  ) async {
    await mount(tester);
    source.answer(1);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    await tester.pump(const Duration(milliseconds: 1000));
    lifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 8));
    expect(beeps, 0);
    expect(transitions, 0);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('3'), findsOneWidget);
    expect(offsets, [Duration.zero]);
    await tester.pump(const Duration(milliseconds: 1250));
    expect(find.text('2'), findsOneWidget);
    final before = stops;
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 10));
    expect(stops, before + 1);
    expect(transitions, 0);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(offsets, [
      Duration.zero,
      const Duration(milliseconds: 1250),
    ]);
    await tester.pump(const Duration(milliseconds: 749));
    expect(find.text('2'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(transitions, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(transitions, 1);
    expect(stops, 2);
  });

  testWidgets('START 직전에 다른 경로가 덮여도 닫은 후 한 번만 게임에 진입한다', (
    tester,
  ) async {
    await mount(tester);
    source.answer(1);
    await tester.pump(const Duration(seconds: 4));
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(TimeCountScreen)),
        builder: (_) => const AlertDialog(title: Text('일시 중지')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect(transitions, 0);
    expect(stops, 1);
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1499));
    expect(transitions, 0);
    expect(offsets.last, const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(transitions, 1);
    await tester.pump(const Duration(seconds: 6));
    expect(transitions, 1);
  });
}
