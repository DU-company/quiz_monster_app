import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

class QuizStartButton extends ConsumerWidget {
  final String label;
  final void Function(VoidCallback onContinue) onStart;

  const QuizStartButton({
    super.key,
    required this.label,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(interstitialAdViewModelProvider);
    return PrimaryButton(
      label: label,
      onPressed: () => onStart(() {
        if (!context.mounted ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        context.goNamed(TimeCountScreen.routeName);
      }),
    );
  }
}
