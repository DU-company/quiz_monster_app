import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiz_monster/core/service/quiz_icon_cache.dart';

const _url = 'https://quiz.example/a.svg';
const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path d="M2 2h20v20H2z"/></svg>';
const _headers = {'content-type': 'image/svg+xml; charset=utf-8'};
http.Response _ok() => http.Response(_svg, 200, headers: _headers);

void main() {
  test('같은 URL의 동시 요청과 성공한 변환 결과를 공유한다', () async {
    final response = Completer<http.Response>();
    var requests = 0;
    final cache = QuizIconCache(
      client: MockClient((request) {
        requests++;
        expect(request.followRedirects, isFalse);
        return response.future;
      }),
    );
    final first = cache.load(_url);
    final second = cache.load(_url);
    expect(second, same(first));
    response.complete(_ok());
    final data = await first;
    expect(data, isNotNull);
    expect(await cache.load(_url), same(data));
    expect(requests, 1);
  });

  test('캐시 바이트 한도를 넘으면 마지막 사용이 가장 오래된 그림부터 비운다', () async {
    final requests = <String>[];
    final client = MockClient((request) async {
      requests.add(request.url.path);
      return _ok();
    });
    final size = (await QuizIconCache(
      client: client,
    ).load(_url))!.lengthInBytes;
    requests.clear();
    final cache = QuizIconCache(client: client, maxBytes: size * 2);
    for (final name in ['a', 'b', 'a', 'c', 'a', 'b']) {
      expect(
        await cache.load('https://quiz.example/$name.svg'),
        isNotNull,
      );
    }
    expect(requests, ['/a.svg', '/b.svg', '/c.svg', '/b.svg']);
  });

  test('오프라인·404·리디렉션·형식 및 파싱 실패는 저장하지 않는다', () async {
    final responses = [
      http.Response('', 404),
      http.Response(_svg, 302, headers: _headers),
      http.Response(
        _svg,
        200,
        headers: {'content-type': 'text/html'},
      ),
      http.Response('<svg><bad', 200, headers: _headers),
      http.Response.bytes([0xff, 0xff], 200, headers: _headers),
      http.Response(' ' * 65536 + _svg, 200, headers: _headers),
      _ok(),
    ];
    var offline = true;
    final cache = QuizIconCache(
      client: MockClient((_) async {
        if (offline) throw http.ClientException('offline');
        return responses.removeAt(0);
      }),
    );
    expect(await cache.load(_url), isNull);
    offline = false;
    while (responses.length > 1) {
      expect(await cache.load(_url), isNull);
    }
    expect(await cache.load(_url), isNotNull);
  });

  test('길이 정보가 없는 스트림도 64 KiB까지만 읽는다', () async {
    final cache = QuizIconCache(
      client: MockClient.streaming((request, body) async {
        return http.StreamedResponse(
          Stream.fromIterable([
            List.filled(65536, 32),
            _svg.codeUnits,
          ]),
          200,
          headers: _headers,
        );
      }),
    );
    expect(await cache.load(_url), isNull);
  });
}
