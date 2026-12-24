import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/service/quiz_icon_cache.dart';

final _iconProvider = FutureProvider.autoDispose
    .family<_IconLoader?, String>((ref, url) async {
      final data = await ref.watch(quizIconCacheProvider).load(url);
      return data == null ? null : _IconLoader(data);
    });

class _IconLoader extends BytesLoader {
  const _IconLoader(this.data);
  final ByteData data;

  @override
  Future<ByteData> loadBytes(BuildContext? context) =>
      SynchronousFuture(data);

  @override
  String toString() => 'QuizTopicIcon';
}

class QuizTopicIcon extends ConsumerWidget {
  const QuizTopicIcon({
    super.key,
    required this.iconUrl,
    required this.size,
  });

  final String? iconUrl;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = iconUrl;
    final request = url == null || url.isEmpty
        ? null
        : ref.watch(_iconProvider(url));
    if (request?.isLoading ?? false) {
      return SizedBox.square(dimension: size);
    }
    final loader = request?.value;
    final fallback = SvgPicture.asset(
      'assets/icons/quiz-default.svg',
      width: size,
      height: size,
      excludeFromSemantics: true,
    );
    return SizedBox.square(
      dimension: size,
      child: loader == null
          ? fallback
          : SvgPicture(
              loader,
              key: ValueKey(url),
              width: size,
              height: size,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}
