import 'package:flutter/material.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';

Future<bool> confirmDrawReset(
  BuildContext context,
  AppTheme theme,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          backgroundColor: theme.color.canvas,
          title: Text('추첨 내역을 초기화할까요?', style: theme.typo.quizTitle),
          content: Text(
            '참여자는 그대로 두고 다시 시작해요.',
            style: theme.typo.quizSubtitle,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text('취소', style: theme.typo.quizTitle),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(
                '초기화',
                style: theme.typo.quizTitle.copyWith(
                  color: theme.color.primary,
                ),
              ),
            ),
          ],
        ),
      ) ??
      false;
}
