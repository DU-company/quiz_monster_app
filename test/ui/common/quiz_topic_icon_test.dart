import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiz_monster/core/service/quiz_icon_cache.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';

const _old = 'https://quiz.example/old.svg';
const _new = 'https://quiz.example/new.svg';
const _fallback = SvgAssetLoader('assets/icons/quiz-default.svg');
const _headers = {'content-type': 'image/svg+xml'};
http.Response _ok() => http.Response(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
  '<circle cx="12" cy="12" r="6"/></svg>',
  200,
  headers: _headers,
);

Future<void> Function(String?) _show(
  WidgetTester tester,
  MockClientHandler handler,
) {
  final client = MockClient(handler);
  final container = ProviderContainer(
    overrides: [
      quizIconCacheProvider.overrideWithValue(
        QuizIconCache(client: client),
      ),
    ],
  );
  addTearDown(client.close);
  addTearDown(container.dispose);
  return (url) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Center(child: QuizTopicIcon(iconUrl: url, size: 32)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(QuizTopicIcon)),
      const Size.square(32),
    );
  };
}

BytesLoader _loader(WidgetTester tester) =>
    tester.widget<SvgPicture>(find.byType(SvgPicture)).bytesLoader;

void main() {
  testWidgets('응답 대기 중에는 아이콘 자리를 비워 두고 성공하면 원격 그림만 보여 준다', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final show = _show(tester, (_) => response.future);
    await show(_old);
    final slot = tester.getRect(find.byType(QuizTopicIcon));
    expect(find.byType(SvgPicture), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(SvgPicture), findsNothing);
    response.complete(_ok());
    await tester.pumpAndSettle();
    expect(_loader(tester), isNot(isA<SvgAssetLoader>()));
    expect(tester.getRect(find.byType(SvgPicture)), slot);
  });

  testWidgets('이전 요청이 늦게 도착해도 교체한 그림을 유지하고 해제하면 기본 그림을 쓴다', (
    tester,
  ) async {
    final old = Completer<http.Response>();
    final show = _show(
      tester,
      (request) async =>
          request.url.toString() == _old ? old.future : _ok(),
    );
    await show(_old);
    expect(find.byType(SvgPicture), findsNothing);
    await show(_new);
    final current = _loader(tester);
    expect(current, isNot(isA<SvgAssetLoader>()));
    old.complete(_ok());
    await tester.pumpAndSettle();
    expect(_loader(tester), same(current));
    await show(null);
    expect(_loader(tester), _fallback);
  });

  testWidgets('잘못된 SVG는 기본 그림으로 대체하고 다시 등장하면 재시도한다', (tester) async {
    var requests = 0;
    final show = _show(
      tester,
      (_) async => ++requests == 1
          ? http.Response('<svg><bad', 200, headers: _headers)
          : _ok(),
    );
    await show(_old);
    expect(_loader(tester), _fallback);
    await show(null);
    await show(_old);
    expect(requests, 2);
    expect(_loader(tester), isNot(isA<SvgAssetLoader>()));
  });

  testWidgets('타임아웃 뒤 늦은 응답을 버리고 다음 요청을 허용한다', (tester) async {
    final first = Completer<http.Response>();
    var requests = 0;
    final show = _show(
      tester,
      (_) async => ++requests == 1 ? first.future : _ok(),
    );
    await show(_old);
    expect(find.byType(SvgPicture), findsNothing);
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(_loader(tester), _fallback);
    first.complete(_ok());
    await show(null);
    await show(_old);
    expect(requests, 2);
    expect(_loader(tester), isNot(isA<SvgAssetLoader>()));
  });
}
