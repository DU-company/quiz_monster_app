import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';

class MeasurementAppBar extends ConsumerWidget {
  final String title;
  final VoidCallback onTapBack;
  final int step;
  final int rounds;
  const MeasurementAppBar({
    super.key,
    required this.title,
    required this.onTapBack,
    required this.step,
    this.rounds = 5,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final appBar = sectionAppBar(
      context,
      theme,
      title,
      onBack: onTapBack,
      trailing: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$step/$rounds 회',
            semanticsLabel: '총 $rounds회 중 $step회차',
            style: theme.typo.quizSubtitle,
          ),
        ),
      ),
    );
    return SizedBox(
      height: appBar.preferredSize.height,
      child: appBar,
    );
  }
}
