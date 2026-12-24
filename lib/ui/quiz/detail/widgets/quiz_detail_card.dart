import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';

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

  const QuizDetailCard({
    super.key,
    required this.detail,
    this.index = 0,
    this.imageAttempt,
    this.onImageResult,
    this.imageFailureMessage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);

    return Container(
      decoration: BoxDecoration(
        color: theme.color.onPrimary.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      margin: EdgeInsets.symmetric(vertical: 16),
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: Column(
        children: [
          /// Level
          renderStars(),
          const SizedBox(height: 16),

          /// 이미지 링크가 있으면 이미지를 보여준다
          if (detail.imgUrl != null)
            Expanded(
              child: imageFailureMessage != null
                  ? Center(
                      child: Text(
                        imageFailureMessage!,
                        textAlign: TextAlign.center,
                        style: theme.typo.subtitle1.copyWith(
                          color: theme.color.secondary,
                        ),
                      ),
                    )
                  : _ImageBox(
                      key: ValueKey((
                        index,
                        detail.id,
                        detail.imgUrl,
                      )),
                      imgUrl: detail.imgUrl!,
                      attempt: imageAttempt,
                      onResult: onImageResult,
                    ),
            ),

          /// 질문이 있다면 질문을 UI에 보여준다
          if (detail.question != null)
            Expanded(child: _QuestionBox(question: detail.question!)),
        ],
      ),
    );
  }

  ///---------------------------------------------------------------------------
  Widget renderStars() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        final isEmpty = index + 1 > detail.level;
        return Icon(
          size: 40,
          isEmpty ? Icons.star_border : Icons.star,
          color: isEmpty ? Colors.white : Colors.yellow,
        );
      }),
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
      image: ref.watch(quizImageProvider)(widget.imgUrl),
      frameBuilder: (_, child, frame, _) {
        if (!active) return child;
        if (frame != null) {
          _afterFrame(true);
          return child;
        }
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpinKitThreeBounce(
                  color: theme.color.secondary,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  '이미지를 불러오는 중이에요',
                  style: theme.typo.subtitle1.copyWith(
                    color: theme.color.secondary,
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

class _QuestionBox extends ConsumerWidget {
  final String question;
  const _QuestionBox({required this.question});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);

    return SizedBox(
      height: 180,
      child: Center(
        child: Text(
          'Q) $question',
          textAlign: TextAlign.center,
          style: theme.typo.headline6.copyWith(
            fontSize: context.layout(32, mobile: 24),
          ),
        ),
      ),
    );
  }
}
