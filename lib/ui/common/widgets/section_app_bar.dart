import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_text.dart';

void returnToQuizHome(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.goNamed(QuizScreen.routeName);
  }
}

PreferredSizeWidget sectionAppBar(
  BuildContext context,
  AppTheme theme,
  String title, {
  VoidCallback? onBack,
}) {
  final scaledTitle = MediaQuery.textScalerOf(context).scale(18);
  return AppBar(
    centerTitle: true,
    toolbarHeight:
        60 + (scaledTitle - 18).clamp(0, double.infinity) * 1.3,
    backgroundColor: theme.color.canvas,
    foregroundColor: theme.color.ink,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    title: Text(
      title.contains('[') ? keepQuizWordsTogether(title) : title,
      semanticsLabel: title,
      style: theme.typo.quizTitle,
      textAlign: TextAlign.center,
      maxLines: 2,
    ),
    leadingWidth: 58,
    leading: Padding(
      padding: const EdgeInsets.only(left: 10),
      child: IconButton(
        tooltip: '뒤로 가기',
        color: theme.color.ink,
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 24),
        onPressed: onBack ?? () => returnToQuizHome(context),
      ),
    ),
  );
}
