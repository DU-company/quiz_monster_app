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
    // 광고 도중 회전하면 버튼이 옮겨지므로 설정 라우트의 생명주기를 기준으로 한다.
    final route = ModalRoute.of(context);
    final router = GoRouter.maybeOf(context);
    return PrimaryButton(
      label: label,
      onPressed: () => onStart(() {
        if (route?.isCurrent != true) {
          return;
        }
        router?.goNamed(TimeCountScreen.routeName);
      }),
    );
  }
}
