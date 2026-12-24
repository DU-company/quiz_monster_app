import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';

class QuizCard extends ConsumerWidget {
  const QuizCard.fromModel({
    super.key,
    required this.model,
    required this.isLiked,
    required this.onLikePressed,
    this.grid = false,
    this.subtitle,
  });

  final QuizModel model;
  final bool isLiked;
  final VoidCallback onLikePressed;
  final bool grid;
  final String? subtitle;

  // 좁은 카드에서 '[인물]' 같은 단어가 두 줄로 갈라지지 않게 한다.
  // 화면 읽기에는 구분 문자가 없는 원문을 제공한다.
  String _wrapWords(String value) => grid
      ? value.replaceAllMapped(
          RegExp(r'\S+'),
          (word) => word[0]!.characters.join('\u2060'),
        )
      : value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final layout = theme.layout;
    final description = subtitle ?? model.subTitle;

    final iconSize = grid ? 36.0 : layout.quizIconSize;
    final icon = SvgPicture.asset(
      'assets/icons/quiz-default.svg',
      width: iconSize,
      height: iconSize,
      excludeFromSemantics: true,
    );

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _wrapWords(model.title),
          semanticsLabel: model.title,
          style: grid
              ? theme.typo.quizTitle.copyWith(
                  fontSize: 16.5,
                  letterSpacing: -0.7,
                )
              : theme.typo.quizTitle,
        ),
        if (description.isNotEmpty) ...[
          SizedBox(height: grid ? 3 : 6),
          Text(
            _wrapWords(description),
            semanticsLabel: description,
            style: grid
                ? theme.typo.quizSubtitle.copyWith(
                    fontSize: 13,
                    letterSpacing: -0.45,
                  )
                : theme.typo.quizSubtitle,
          ),
        ],
      ],
    );
    final like = IconButton(
      tooltip: isLiked ? '찜 해제' : '찜하기',
      constraints: BoxConstraints.tight(
        Size.square(layout.touchTarget),
      ),
      onPressed: onLikePressed,
      color: isLiked ? theme.color.primary : theme.color.inactive,
      icon: Icon(
        isLiked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
        size: 21,
      ),
    );

    if (grid) {
      return Container(
        constraints: const BoxConstraints(minHeight: 147),
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 14),
        decoration: BoxDecoration(
          color: theme.color.mutedSurface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: icon,
                    ),
                  ),
                ),
                like,
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 18, right: 10),
              child: text,
            ),
          ],
        ),
      );
    }

    return Container(
      color: theme.color.canvas,
      padding: EdgeInsets.only(
        left: layout.pagePadding,
        right: layout.gap,
      ),
      child: Row(
        children: [
          icon,
          SizedBox(width: layout.quizIconGap),
          Expanded(
            child: Container(
              constraints: BoxConstraints(
                minHeight: layout.quizRowHeight,
              ),
              padding: EdgeInsets.symmetric(vertical: layout.gap),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: theme.color.divider),
                ),
              ),
              child: Row(
                children: [
                  Expanded(child: text),
                  like,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
