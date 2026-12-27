import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/router/router_provider.dart';
import 'package:quiz_monster/core/service/quiz_icon_cache.dart';
import 'package:quiz_monster/core/service/supabase_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_card.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('공유 아이콘 교체·해제 후 찜에서 시작하면 같은 퀴즈 ID로 한 번만 집계한다', (
    tester,
  ) async {
    const host = 'https://quiz.invalid';
    const bucket = '/storage/v1/object/public/quiz-icons/';
    const shared = '00000000-0000-4000-8000-000000000001.svg';
    const replacement = '00000000-0000-4000-8000-000000000002.svg';
    const original = {
      'id': 101,
      'title': '기존 퀴즈',
      'subTitle': '같은 주제',
      'desc': '설명',
      'game_type': 'question',
      'quiz_group': 'guess',
      'icon_path': shared,
    };
    final edited = <String, Object?>{
      ...original,
      'id': 102,
      'title': '신규 퀴즈',
    };
    final downloads = <String>[];
    final starts = <Object?>[];
    final questions = <Object?>[];
    final unexpected = <String>[];
    var lists = 0;
    final httpClient = MockClient((request) async {
      http.Response json(Object data) => http.Response(
        jsonEncode(data),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
        request: request,
      );
      final path = request.url.path;
      switch ((request.method, path)) {
        case ('GET', '/rest/v1/quiz'):
          lists++;
          return json([original, edited]);
        case ('POST', '/rest/v1/rpc/record_quiz_start'):
          starts.add(jsonDecode(request.body));
          return http.Response('', 204, request: request);
        case ('POST', '/rest/v1/rpc/random_pagination'):
          questions.add(jsonDecode(request.body));
          return json([
            {
              'id': 'q1',
              'level': 1,
              'question': '질문',
              'answer': '정답',
            },
          ]);
        case ('GET', _) when path.startsWith(bucket):
          downloads.add(path.substring(bucket.length));
          return http.Response(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
            '<circle cx="12" cy="12" r="6"/></svg>',
            200,
            headers: {'content-type': 'image/svg+xml'},
          );
      }
      unexpected.add(path);
      return http.Response('', 404, request: request);
    });
    // Supabase의 JSON isolate 초기화는 위젯 테스트용 가상 시계 밖에서 실행한다.
    late final SupabaseClient client;
    await tester.runAsync(() async {
      client = SupabaseClient(host, 'test', httpClient: httpClient);
    });
    SharedPreferences.setMockInitialValues({
      'wishlist': ['102'],
    });
    final container = ProviderContainer(
      overrides: [
        supabaseProvider.overrideWithValue(client),
        // 디버그 기본 차단을 유지하면서 모의 HTTP 클라이언트로 RPC를 검증한다.
        quizStatisticsDataSourceProvider.overrideWithValue(
          SupabaseQuizStatisticsDataSource(client),
        ),
        quizIconCacheProvider.overrideWithValue(
          QuizIconCache(client: httpClient),
        ),
        monetizationSettingsProvider.overrideWithValue(
          const AsyncData({}),
        ),
      ],
    );
    final router = container.read(goRouterProvider);
    addTearDown(httpClient.close);
    addTearDown(client.dispose);
    addTearDown(container.dispose);
    addTearDown(router.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: container.read(themeProvider),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    QuizCard card(int id) =>
        tester.widget<QuizCard>(find.byKey(ValueKey(id)));
    Finder remote(String path) =>
        find.byKey(ValueKey<String?>('$host$bucket$path'));
    Future<void> refresh() async {
      await container
          .read(quizViewModelProvider.notifier)
          .getQuizList();
      await tester.pumpAndSettle();
      expect(card(101).model.iconUrl, '$host$bucket$shared');
      expect(card(101).isLiked, isFalse);
      expect(card(102).isLiked, isTrue);
      expect(starts, isEmpty);
    }

    expect(downloads, [shared]);
    expect(remote(shared), findsNWidgets(2));
    edited['title'] = '변경된 퀴즈';
    await refresh();
    expect(find.text('변경된 퀴즈'), findsOneWidget);
    expect(remote(shared), findsNWidgets(2));
    edited['icon_path'] = replacement;
    await refresh();
    expect(remote(shared), findsOneWidget);
    expect(remote(replacement), findsOneWidget);
    edited['icon_path'] = null;
    await refresh();
    expect(remote(shared), findsOneWidget);
    expect(remote(replacement), findsNothing);
    expect(card(102).model.iconUrl, isNull);

    await tester.tap(find.byTooltip('찜한 퀴즈'));
    await tester.pumpAndSettle();
    expect(find.text('기존 퀴즈'), findsNothing);
    final fallback = find.descendant(
      of: find.byType(QuizCard),
      matching: find.byType(SvgPicture),
    );
    expect(
      tester.widget<SvgPicture>(fallback).bytesLoader,
      const SvgAssetLoader('assets/icons/quiz-default.svg'),
    );
    for (final label in ['변경된 퀴즈', '게임 설정하기', '다음']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(starts, isEmpty);
    await tester.tap(find.text('시작하기'));
    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    expect(find.byType(TimeCountScreen), findsOneWidget);
    expect(
      container.read(quizRoundProvider)?.entry,
      GameEntry.wishlist,
    );
    expect(starts, [
      {'p_quiz_id': 102},
    ]);
    expect(questions, [
      {'p_qid': 102, 'p_take': 30},
    ]);
    expect(lists, 4);
    expect(downloads, [shared, replacement]);
    expect(unexpected, isEmpty);
  });
}
