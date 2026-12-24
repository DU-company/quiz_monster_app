import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';

class QuizCard extends ConsumerWidget {
  const QuizCard.fromModel({
    super.key,
    required this.model,
    required this.isLiked,
    required this.onLikePressed,
  });

  final QuizModel model;
  final bool isLiked;
  final VoidCallback onLikePressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final layout = theme.layout;

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(model.title, style: theme.typo.quizTitle),
        if (model.subTitle.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(model.subTitle, style: theme.typo.quizSubtitle),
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
      ),
    );

    return Container(
      color: theme.color.canvas,
      padding: EdgeInsets.symmetric(horizontal: layout.gap),
      child: Row(
        children: [
          QuizTopicIcon(model: model),
          SizedBox(width: layout.gap),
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
