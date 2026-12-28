import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiz_monster/core/exception/quiz_statistics_exception.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:quiz_monster/data/repositories/quiz_statistics_repository.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_view_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'quiz_statistics_test.dart' show FakeStatisticsSource;

void main() {
  late ProviderContainer app;
  late FakeStatisticsSource source;
  setUp(() {
    source = FakeStatisticsSource();
    app = ProviderContainer.test(
      overrides: [
        quizStatisticsDataSourceProvider.overrideWithValue(source),
      ],
    );
  });

  test('미니게임 RPC에는 고정 게임 키 하나만 보낸다', () async {
    final calls = <http.Request>[];
    final client = SupabaseClient(
      'https://example.invalid',
      'test',
      httpClient: MockClient((request) async {
        calls.add(request);
        return http.Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    final dataSource = SupabaseQuizStatisticsDataSource(client);
    for (final game in MiniGameKey.values) {
      await dataSource.recordMiniGameStart(game);
    }
    expect(calls.map((r) => jsonDecode(r.body)), [
      for (final key in [
        'dice',
        'yut',
        'wheel',
        'balls',
        'wake',
        'reaction',
        'sense_timer',
      ])
        {'p_game_key': key},
    ]);
    for (final request in calls) {
      expect(request.method, 'POST');
      expect(request.url.path, '/rest/v1/rpc/record_mini_game_start');
    }
  });

  for (final game in ThrowGame.values) {
    test('$game 개수 변경·연타·완료는 제외하고 실제 던지기마다 한 번 집계한다', () {
      final provider = throwViewModelProvider(game);
      app.listen(provider, (_, _) {});
      final model = app.read(provider.notifier);
      model.setCount(3);
      expect(source.miniGames, isEmpty);
      expect(model.roll(), isTrue);
      expect(model.roll(), isFalse);
      model.settle(app.read(provider).rollId);
      expect(source.miniGames.single.name, game.name);
      expect(model.roll(), isTrue);
      expect(source.miniGames.map((k) => k.name), [
        game.name,
        game.name,
      ]);
      expect(source.ids, isEmpty);
    });
  }

  for (final game in DrawGame.values) {
    test('$game 빈 명단·수정·연타·초기화는 제외하고 뽑기만 집계한다', () {
      final provider = drawViewModelProvider(game);
      app.listen(provider, (_, _) {});
      final model = app.read(provider.notifier);
      expect(model.start(), isFalse);
      model.setEntries(['참가자']);
      expect(source.miniGames, isEmpty);
      expect(model.start(), isTrue);
      expect(model.start(), isFalse);
      model.settle(app.read(provider).runId);
      if (game == DrawGame.balls) expect(model.start(), isFalse);
      model.reset();
      expect(source.miniGames.single.name, game.name);
      expect(model.start(), isTrue);
      expect(source.miniGames.map((k) => k.name), [
        game.name,
        game.name,
      ]);
      expect(source.ids, isEmpty);
    });
  }

  testWidgets('통계가 지연되거나 실패해도 게임을 이어가고 재전송하지 않는다', (tester) async {
    final request = Completer<void>();
    source.response = () => request.future;
    final provider = throwViewModelProvider(ThrowGame.yut);
    app.listen(provider, (_, _) {});
    final game = app.read(provider.notifier);
    expect(game.roll(), isTrue);
    game.settle(app.read(provider).rollId);
    source.response = () => throw StateError('offline');
    expect(game.roll(), isTrue);
    await tester.pump(const Duration(seconds: 11));
    request.completeError(StateError('late'));
    await tester.pump();
    expect(source.miniGames, [MiniGameKey.yut, MiniGameKey.yut]);
    expect(app.read(provider).phase, ThrowPhase.rolling);
    await expectLater(
      QuizStatisticsRepository(
        source,
      ).recordMiniGameStart(MiniGameKey.yut),
      throwsA(isA<QuizStatisticsException>()),
    );
  });
}
