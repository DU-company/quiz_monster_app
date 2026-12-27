import 'package:flutter/material.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';

class QuizDetailLayout extends StatelessWidget {
  final Widget body;
  final Widget footer;
  final bool limitFooter;
  const QuizDetailLayout({
    super.key,
    required this.body,
    required this.footer,
    this.limitFooter = true,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: body),
          if (context.isTabletLandscape && limitFooter)
            Center(child: SizedBox(width: 600, child: footer))
          else
            footer,
        ],
      ),
    );
  }
}
