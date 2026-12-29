import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/router/router_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_screen.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_sound.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_screen.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_sound.dart';
import 'package:quiz_monster/ui/mini_game/wake/wake_screen.dart';
import 'package:quiz_monster/ui/mini_game/wake/wake_sound.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;

class _Catalog extends QuizViewModel {
  _Catalog(this.initial);
  final PaginationState initial;

  @override
  PaginationState build() => initial;
}

class _StartAd extends InterstitialAdViewModel {
  int starts = 0;

  @override
  InterstitialStatus build() => InterstitialStatus.idle;

  @override
  void showBeforeStart({
    required int roundId,
    required VoidCallback onContinue,
  }) {
    starts++;
    onContinue();
  }
}

// 목록 로딩 표시가 계속 움직이므로 경로 전환에 필요한 프레임만 진행한다.
Future<void> _transition(WidgetTester tester) async {
  for (var frame = 0; frame < 9; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final (label, catalog) in [
    ('로딩', PaginationLoading()),
    ('실패', PaginationError(message: '목록 오류')),
    ('성공', PaginationSuccess(items: [quiz(1)])),
  ]) {
    testWidgets('목록 $label 중에도 일곱 게임을 바로 실행하고 퀴즈·광고 시작 없이 복귀한다', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final stats = FakeStatisticsSource();
      final ad = _StartAd();
      final container = ProviderContainer(
        overrides: [
          wakeSoundProvider.overrideWithValue((
            snore: (play: (_) {}, stop: () {}),
            click: (play: (_) {}, stop: () {}),
          )),
          drawSoundProvider.overrideWith(
            (ref, game) => (play: (_) {}, stop: () {}),
          ),
          throwSoundProvider.overrideWith(
            (ref, game) => (play: (_) {}, stop: () {}),
          ),
          quizViewModelProvider.overrideWith(() => _Catalog(catalog)),
          quizStatisticsDataSourceProvider.overrideWithValue(stats),
          monetizationSettingsProvider.overrideWithValue(
            const AsyncData({}),
          ),
          interstitialAdViewModelProvider.overrideWith(() => ad),
        ],
      );
      addTearDown(container.dispose);
      final selected = quiz(41);
      container.read(selectedQuizProvider.notifier).state = selected;
      final router = container.read(goRouterProvider);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: container.read(themeProvider),
            routerConfig: router,
          ),
        ),
      );
      await _transition(tester);
      final names = ['주사위', '윷 던지기', '돌림판', '추첨볼'];
      final x = names
          .map((name) => tester.getCenter(find.text(name)).dx)
          .toList();
      expect(x, orderedEquals([...x]..sort()));
      expect(find.text('1 / 2'), findsNothing);
      final plays = <String>[];
      for (final (name, screen, action, game) in [
        ('주사위', DiceScreen, '굴리기', ThrowGame.dice),
        ('윷 던지기', YutScreen, '던지기', ThrowGame.yut),
        ('돌림판', WheelScreen, '돌림판 돌리기', DrawGame.wheel),
        ('추첨볼', BallDrawScreen, '공 뽑기', DrawGame.balls),
      ]) {
        await tester.tap(find.text(name));
        await _transition(tester);
        expect(find.byType(screen), findsOneWidget);
        if (game is DrawGame) {
          await tester.tap(
            find.text(game == DrawGame.wheel ? '항목 입력' : '이름 입력'),
          );
          await _transition(tester);
          for (final value in ['가', '나']) {
            await tester.enterText(find.byType(TextField), value);
            await tester.testTextInput.receiveAction(
              TextInputAction.done,
            );
            await tester.pump();
          }
          expect(find.text('완료'), findsNothing);
          await tester.binding.handlePopRoute();
          await _transition(tester);
        }
        expect(stats.miniGames.map((game) => game.name), plays);
        await tester.tap(find.text(action));
        await tester.pump();
        plays.add(game.name);
        expect(stats.miniGames.map((game) => game.name), plays);
        if (game is ThrowGame) {
          expect(
            container.read(throwViewModelProvider(game)).phase,
            ThrowPhase.rolling,
          );
        } else {
          expect(
            container
                .read(drawViewModelProvider(game as DrawGame))
                .phase,
            DrawPhase.running,
          );
        }
        if (game == ThrowGame.dice || game == DrawGame.wheel) {
          await tester.pumpAndSettle();
          if (game is ThrowGame) {
            expect(
              container.read(throwViewModelProvider(game)).phase,
              ThrowPhase.settled,
            );
          } else {
            expect(
              container
                  .read(drawViewModelProvider(game as DrawGame))
                  .phase,
              DrawPhase.settled,
            );
          }
          await tester.tap(find.byTooltip('뒤로 가기'));
        } else {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.binding.handlePopRoute();
        }
        await _transition(tester);
        expect(
          find.byType(screen, skipOffstage: false),
          findsNothing,
        );
        final exists = game is ThrowGame
            ? container.exists(throwViewModelProvider(game))
            : container.exists(
                drawViewModelProvider(game as DrawGame),
              );
        expect(exists, isFalse, reason: name);
        expect(find.byType(QuizScreen), findsOneWidget);
        expect(find.text(name).hitTestable(), findsOneWidget);
        expect(container.read(quizViewModelProvider), same(catalog));
        expect(container.read(selectedQuizProvider), same(selected));
        expect(container.read(quizRoundProvider), isNull);
        expect(stats.ids, isEmpty);
        expect(ad.starts, 0);
        expect(container.read(adCountProvider), 0);
      }

      // 다른 게임을 거친 뒤 홈에서 다시 열어도 같은 앱의 확정 항목만 이어진다.
      for (final (name, game) in [
        ('돌림판', DrawGame.wheel),
        ('추첨볼', DrawGame.balls),
      ]) {
        await tester.tap(find.text(name));
        await _transition(tester);
        final restored = container.read(drawViewModelProvider(game));
        expect(restored.entries, ['가', '나']);
        expect(restored.phase, DrawPhase.ready);
        expect(restored.winnerId, isNull);
        expect(restored.history, isEmpty);
        await tester.tap(find.byTooltip('뒤로 가기'));
        await _transition(tester);
      }
      await tester.drag(find.text('추첨볼'), const Offset(-260, 0));
      await _transition(tester);
      expect(find.text('2 / 2'), findsNothing);
      await tester.tap(find.bySemanticsLabel('퀴몬 깨우기'));
      await _transition(tester);
      expect(find.byType(WakeScreen), findsOneWidget);
      expect(stats.miniGames.map((game) => game.name), plays);
      await tester.tap(find.bySemanticsLabel('1번 버튼'));
      await _transition(tester);
      await tester.tap(find.byTooltip('뒤로 가기'));
      await _transition(tester);
      expect(
        find.bySemanticsLabel('퀴몬 깨우기').hitTestable(),
        findsOneWidget,
      );
      expect(stats.miniGames.map((game) => game.name), [
        'dice',
        'yut',
        'wheel',
        'balls',
        'wake',
      ]);
      for (final (label, key) in [
        ('반응속도', 'reaction'),
        ('감각 타이머', 'sense_timer'),
      ]) {
        await tester.tap(find.bySemanticsLabel(label));
        await _transition(tester);
        expect(find.text('1/5 회'), findsOneWidget);
        if (key == 'sense_timer') {
          expect(stats.miniGames.last.rpcKey, 'reaction');
          await tester.tap(find.text('시작'));
          await tester.pump();
        }
        expect(stats.miniGames.last.rpcKey, key);
        expect(container.read(quizRoundProvider), isNull);
        if (catalog is PaginationLoading) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.byTooltip('뒤로 가기'));
        }
        await tester.pump();
        expect(find.text('종료하기'), findsNothing);
        await _transition(tester);
        expect(
          find.bySemanticsLabel(label).hitTestable(),
          findsOneWidget,
        );
        expect(container.read(selectedQuizProvider), same(selected));
      }
      expect(stats.ids, isEmpty);
      expect(ad.starts, 0);
      expect(container.read(adCountProvider), 0);
    });
  }
}
