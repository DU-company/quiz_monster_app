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
  String backTooltip = '뒤로 가기',
  bool usePrimaryColor = false,
  Widget? trailing,
}) {
  final scaledTitle = MediaQuery.textScalerOf(context).scale(18);
  final colors = theme.color;
  final foreground = usePrimaryColor ? colors.onPrimary : colors.ink;
  const sideWidth = 58.0;
  return AppBar(
    centerTitle: true,
    titleSpacing: 0,
    toolbarHeight:
        60 + (scaledTitle - 18).clamp(0, double.infinity) * 1.3,
    backgroundColor: usePrimaryColor ? colors.primary : colors.canvas,
    foregroundColor: foreground,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    title: Text(
      title.contains('[') ? keepQuizWordsTogether(title) : title,
      semanticsLabel: title,
      style: theme.typo.quizTitle.copyWith(color: foreground),
      textAlign: TextAlign.center,
      maxLines: 2,
    ),
    leadingWidth: sideWidth,
    leading: Padding(
      padding: const EdgeInsets.only(left: 10),
      child: IconButton(
        tooltip: backTooltip,
        color: foreground,
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 24),
        onPressed: onBack ?? () => returnToQuizHome(context),
      ),
    ),
    // 긴 제목과 회차 표시가 있어도 제목의 중심은 화면 가운데에 둔다.
    actions: [SizedBox(width: sideWidth, child: trailing)],
  );
}
