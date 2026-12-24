import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

const startAdNotice = '게임 시작 전에 전면 광고가 나올 수 있어요.';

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StartAdNotice(),
        PrimaryButton(
          label: label,
          onPressed: () => onStart(() {
            if (!context.mounted ||
                ModalRoute.of(context)?.isCurrent != true) {
              return;
            }
            context.goNamed(TimeCountScreen.routeName);
          }),
        ),
      ],
    );
  }
}

class StartAdNotice extends ConsumerWidget {
  const StartAdNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      monetizationEnabledProvider(MonetizationFeature.interstitial),
    );
    if (!enabled) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        startAdNotice,
        textAlign: TextAlign.center,
        style: ref
            .watch(themeServiceProvider)
            .typo
            .body2
            .copyWith(fontSize: 13),
      ),
    );
  }
}
