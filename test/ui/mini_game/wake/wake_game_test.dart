import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/mini_game/wake/view_model/wake_view_model.dart';
import 'package:quiz_monster/ui/mini_game/wake/wake_screen.dart';
import 'package:quiz_monster/ui/mini_game/wake/wake_sound.dart';
import 'package:quiz_monster/ui/mini_game/wake/widgets/wake_face_painter.dart';

import '../../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource;
import '../../ad/fake_banner.dart';

class _Traps extends Fake implements Random {
  _Traps(this.traps);
  final List<int> traps;

  @override
  int nextInt(int max) {
    expect(max, 12);
    return traps.removeAt(0);
  }
}

void main() {
  late FakeStatisticsSource stats;
  late FakeBannerSdk sdk;
  late List<String> sounds;
  late ProviderContainer app;
  setUp(() {
    stats = FakeStatisticsSource();
    sdk = FakeBannerSdk();
    sounds = [];
    app = ProviderContainer.test(
      overrides: [
        quizStatisticsDataSourceProvider.overrideWithValue(stats),
        wakeRandomProvider.overrideWithValue(_Traps([11, 0, 4])),
        wakeSoundProvider.overrideWithValue((
          snore: (
            play: (_) => sounds.add('코골이'),
            stop: () => sounds.add('코골이 중단'),
          ),
          click: (
            play: (_) => sounds.add('딸깍'),
            stop: () => sounds.add('딸깍 중단'),
          ),
        )),
        interstitialAdLoaderProvider.overrideWithValue(null),
        interstitialAdFreeProvider.overrideWithValue(false),
        monetizationSettingsProvider.overrideWithValue(
          const AsyncData({MonetizationFeature.miniGameBanner}),
        ),
        bannerAdSdkProvider.overrideWithValue(sdk.sdk),
        bannerWidgetBuilderProvider.overrideWithValue(sdk.widget),
      ],
    );
  });

  test('매 판 한 개만 기상 버튼이고 중복·범위 밖 입력은 무시하며 첫 입력만 집계한다', () async {
    final game = app.listen(wakeViewModelProvider, (_, _) {});
    final vm = app.read(wakeViewModelProvider.notifier);
    expect(vm.press(-1), isFalse);
    expect(vm.press(12), isFalse);
    expect(stats.miniGames, isEmpty);
    for (var i = 0; i < 11; i++) {
      expect(vm.press(i), isTrue);
      expect(vm.press(i), isFalse);
      expect(game.read().remaining, 11 - i);
      expect(game.read().trigger, isNull);
    }
    expect(vm.press(11), isTrue);
    expect(game.read().trigger, 11);
    expect(stats.miniGames, [MiniGameKey.wake]);
    vm.reset();
    expect(game.read().pressed, isEmpty);
    expect(vm.press(0), isTrue);
    expect(game.read().trigger, 0);
    expect(vm.press(1), isFalse);
    vm.reset();
    expect(vm.press(4), isTrue);
    expect(game.read().trigger, 4);
    expect(stats.miniGames, List.filled(3, MiniGameKey.wake));
    game.close();
    await app.pump();
    expect(vm.press(1), isFalse);
  });

  Future<void> mount(
    WidgetTester tester, {
    bool reduced = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: MaterialApp(
          theme: app.read(themeProvider),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: const WakeScreen(),
        ),
      ),
    );
    await tester.pump();
  }

  Finder button(int n) => find.bySemanticsLabel('$n번 버튼');
  WakeFacePainter face(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((p) => p.painter)
      .whereType<WakeFacePainter>()
      .single;

  testWidgets('같은 버튼은 한 번만 누르고 기상 시 코골이만 끊으며 다시 시작해도 배너는 유지한다', (
    tester,
  ) async {
    await mount(tester);
    final banner = sdk.ads.single..loaded();
    await tester.pump();
    final initial = tester.getRect(find.byKey(ObjectKey(banner)));
    expect(sounds, ['코골이']);
    expect(
      find.byIcon(Icons.question_mark_rounded),
      findsNWidgets(12),
    );
    await tester.tap(button(1));
    await tester.tap(button(1));
    await tester.pump();
    expect(sounds, ['코골이', '딸깍']);
    expect(find.text('남은 버튼 11개'), findsOneWidget);
    expect(find.bySemanticsLabel('1번 버튼, 누름'), findsOneWidget);
    await tester.tap(button(12));
    await tester.pumpAndSettle();
    expect(face(tester).awake, isTrue);
    expect(sounds, ['코골이', '딸깍', '코골이 중단', '딸깍']);
    expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);
    await tester.tap(find.text('다시 한 판'));
    await tester.pump();
    expect(face(tester).awake, isFalse);
    expect(
      find.byIcon(Icons.question_mark_rounded),
      findsNWidgets(12),
    );
    expect(sounds.last, '코골이');
    expect(stats.miniGames, [MiniGameKey.wake]);
    expect(sdk.ads, [banner]);
    expect(tester.getRect(find.byKey(ObjectKey(banner))), initial);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(sounds.last, '딸깍 중단');
    expect(sounds[sounds.length - 2], '코골이 중단');
  });

  testWidgets('앱과 경로가 가려지면 소리를 멈추고, 잠든 상태에서만 반복음을 다시 켠다', (
    tester,
  ) async {
    await mount(tester);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.paused);
    await tester.pump();
    expect(sounds, ['코골이', '코골이 중단', '딸깍 중단']);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(sounds.last, '코골이');
    final context = tester.element(find.byType(WakeScreen));
    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(),
    );
    await tester.pumpAndSettle();
    expect(sounds.last, '딸깍 중단');
    Navigator.of(context).pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(sounds.last, '코골이');
    await tester.tap(button(12));
    await tester.pumpAndSettle();
    expect(face(tester).awake, isTrue);
    sounds.clear();
    lifecycle(AppLifecycleState.paused);
    await tester.pump();
    lifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(sounds, isNot(contains('코골이')));
    expect(face(tester).awake, isTrue);
  });

  testWidgets('작은 화면과 가로 태블릿의 조작 영역과 상태를 유지하고 동작 줄이기에서는 정지한다', (
    tester,
  ) async {
    await mount(tester, reduced: true);
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    final value = face(tester).motion.value;
    final areas = [
      for (var i = 1; i <= 12; i++) tester.getRect(button(i)),
    ];
    for (final (i, rect) in areas.indexed) {
      expect(rect.shortestSide, greaterThanOrEqualTo(48));
      for (final other in areas.skip(i + 1)) {
        expect(
          (rect.center - other.center).distance,
          greaterThanOrEqualTo((rect.width + other.width) / 2),
        );
      }
    }
    await tester.tap(button(3));
    await tester.pump();
    tester.view.physicalSize = const Size(1133, 744);
    await tester.pumpAndSettle();
    final divider = tester.getRect(find.byType(VerticalDivider));
    final restart = tester.getRect(find.text('다시 시작'));
    expect(restart.left, greaterThan(divider.right));
    expect(restart.top, greaterThan(divider.center.dy));
    expect(tester.getRect(button(4)).right, lessThan(divider.left));
    expect(face(tester).motion.value, value);
    expect(find.text('남은 버튼 11개'), findsOneWidget);
    expect(sounds, ['코골이', '딸깍']);
    await tester.tap(find.text('다시 시작'));
    await tester.pumpAndSettle();
    expect(app.read(wakeViewModelProvider).remaining, 12);
    expect(tester.takeException(), isNull);
  });
}
