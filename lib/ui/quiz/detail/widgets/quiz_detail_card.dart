import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_text.dart';

final quizImageProvider = Provider<ImageProvider Function(String)>(
  (ref) =>
      (url) => CachedNetworkImageProvider(url),
);

class QuizDetailCard extends ConsumerWidget {
  final QuizDetailModel detail;
  final int index;
  final int? imageAttempt;
  final ValueChanged<bool>? onImageResult;
  final String? imageFailureMessage;
  final VoidCallback? onRetry;

  const QuizDetailCard({
    super.key,
    required this.detail,
    this.index = 0,
    this.imageAttempt,
    this.onImageResult,
    this.imageFailureMessage,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final image = detail.imgUrl;
    final question = detail.question;
    if (imageFailureMessage != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                imageFailureMessage!,
                textAlign: TextAlign.center,
                style: theme.typo.quizTitle,
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                style: TextButton.styleFrom(
                  foregroundColor: theme.color.primary,
                ),
                label: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      );
    }
    if (image != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          // 긴 변을 맞추되, 세로 공간이 부족해도 가로 사진의 폭은 유지한다.
          builder: (_, box) => Center(
            child: SizedBox.square(
              dimension: box.maxWidth.clamp(
                0.0,
                context.isTabletLandscape ? 820.0 : 640.0,
              ),
              child: _ImageBox(
                key: ValueKey((index, detail.id, image)),
                imgUrl: image,
                attempt: imageAttempt,
                onResult: onImageResult,
              ),
            ),
          ),
        ),
      );
    }
    if (question == null) return const SizedBox.shrink();
    final compact = MediaQuery.sizeOf(context).height < 600;
    final long = question.length > 24;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        child: Text.rich(
          TextSpan(
            text: keepQuizWordsTogether(question),
            semanticsLabel: question,
          ),
          textAlign: TextAlign.center,
          style: theme.typo.quizTitle.copyWith(
            fontSize: compact
                ? 24
                : context.isTabletLandscape && !long
                ? 54
                : context.layout(44, mobile: long ? 28 : 36),
            height: 1.3,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ImageBox extends ConsumerStatefulWidget {
  final String imgUrl;
  final int? attempt;
  final ValueChanged<bool>? onResult;
  const _ImageBox({
    required super.key,
    required this.imgUrl,
    required this.attempt,
    required this.onResult,
  });

  @override
  ConsumerState<_ImageBox> createState() => _ImageBoxState();
}

class _ImageBoxState extends ConsumerState<_ImageBox> {
  int? _reported;

  void _afterFrame(bool success) {
    final attempt = widget.attempt;
    final onResult = widget.onResult;
    if (attempt == null || onResult == null || _reported == attempt) {
      return;
    }
    // 이웃 페이지의 캐시 적중과 같은 이미지의 후속 프레임은 제외한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          widget.attempt != attempt ||
          _reported == attempt ||
          ModalRoute.isCurrentOf(context) == false) {
        return;
      }
      _reported = attempt;
      onResult(success);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final active =
        widget.attempt != null &&
        ModalRoute.isCurrentOf(context) != false;
    if (widget.imgUrl.trim().isEmpty) {
      if (active) _afterFrame(false);
      return const SizedBox.shrink();
    }
    return Image(
      fit: BoxFit.contain,
      // 프레임의 원본 크기를 먼저 읽고 이미지 의미 정보는 테두리와 함께 제공한다.
      excludeFromSemantics: true,
      image: ref.watch(quizImageProvider)(widget.imgUrl),
      frameBuilder: (_, child, frame, _) {
        if (frame != null) {
          if (active) _afterFrame(true);
          return Semantics(
            image: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                child,
                // 가운데 정렬된 원본 비율의 최대 사각형은 contain의 표시 영역과 같다.
                if (child case RawImage(image: final image?))
                  Center(
                    child: AspectRatio(
                      aspectRatio: image.width / image.height,
                      child: DecoratedBox(
                        key: const ValueKey('quiz-image-border'),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: theme.color.divider,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }
        if (!active) return child;
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpinKitThreeBounce(
                  color: theme.color.subtext,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  '이미지를 불러오는 중이에요',
                  style: theme.typo.subtitle1.copyWith(
                    color: theme.color.subtext,
                  ),
                ),
              ],
            ),
          ),
        );
      },
      errorBuilder: (_, _, _) {
        if (active) _afterFrame(false);
        return const SizedBox.shrink();
      },
    );
  }
}
