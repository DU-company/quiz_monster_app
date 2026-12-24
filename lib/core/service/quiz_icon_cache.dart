import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart'
    as vg;

final quizIconCacheProvider = Provider((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return QuizIconCache(client: client);
});

/// 홈과 찜에서 공유한다. 파일 교체 시 URL도 바뀌므로 별도 만료 시각은 없다.
class QuizIconCache {
  QuizIconCache({required this.client, this.maxBytes = 1024 * 1024})
    : assert(maxBytes >= 0);

  final http.Client client;
  final int maxBytes;
  static const _maxFileBytes = 64 * 1024;
  final _pending = <String, Future<ByteData?>>{};
  final _cache = <String, ByteData>{};
  int _usedBytes = 0;

  Future<ByteData?> load(String url) {
    final cached = _cache.remove(url);
    if (cached != null) {
      _cache[url] = cached;
      return SynchronousFuture(cached);
    }
    return _pending.putIfAbsent(
      url,
      () => _load(url).whenComplete(() {
        _pending.remove(url);
      }),
    );
  }

  Future<ByteData?> _load(String url) async {
    final abort = Completer<void>();
    try {
      final request = http.AbortableRequest(
        'GET',
        Uri.parse(url),
        abortTrigger: abort.future,
      )..followRedirects = false;
      final bytes = await _download(request).timeout(
        const Duration(seconds: 8),
        onTimeout: () {
          abort.complete();
          return null;
        },
      );
      if (bytes == null) return null;

      // 정제된 작은 선 아이콘은 바로 처리하고 큰 SVG만 별도 isolate에서 변환한다.
      final data = bytes.length <= 4096
          ? _compile(bytes)
          : await compute(_compile, bytes);
      if (data.lengthInBytes <= maxBytes) {
        while (_usedBytes + data.lengthInBytes > maxBytes) {
          _usedBytes -= _cache
              .remove(_cache.keys.first)!
              .lengthInBytes;
        }
        _cache[url] = data;
        _usedBytes += data.lengthInBytes;
      }
      return data;
    } catch (_) {
      // 다운로드와 해석에 성공한 그림만 캐시해 다음 진입에서 재시도한다.
      return null;
    }
  }

  Future<Uint8List?> _download(http.Request request) async {
    final response = await client.send(request);
    final mime = response.headers['content-type']
        ?.split(';')
        .first
        .trim();
    if (response.statusCode != 200 ||
        mime?.toLowerCase() != 'image/svg+xml' ||
        (response.contentLength ?? 0) > _maxFileBytes) {
      response.stream.listen(null).cancel().ignore();
      return null;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > _maxFileBytes) return null;
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  static ByteData _compile(Uint8List bytes) {
    // flutter_svg의 전역 캐시에 실패한 요청이 남지 않도록 변환 후 전달한다.
    return ByteData.sublistView(
      vg.encodeSvg(
        xml: utf8.decode(bytes),
        debugName: 'quiz icon',
        enableClippingOptimizer: false,
        enableMaskingOptimizer: false,
        enableOverdrawOptimizer: false,
      ),
    );
  }
}
