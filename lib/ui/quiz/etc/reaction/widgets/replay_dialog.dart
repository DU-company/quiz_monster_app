import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/common/widgets/dialog/base_confirm_dialog.dart';
import 'package:quiz_monster/ui/quiz_settings/time/quiz_start_button.dart';

class RecationReplayDialog extends ConsumerWidget {
  final VoidCallback onTapReplay;
  const RecationReplayDialog({super.key, required this.onTapReplay});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return BaseConfirmDialog(
      title: '다시 시작',
      content:
          ref.watch(
            monetizationEnabledProvider(
              MonetizationFeature.interstitial,
            ),
          )
          ? '게임을 다시 시작할까요?\n$startAdNotice'
          : '게임을 다시 시작할까요?',
      confirmLabel: '다시하기',
      onTapConfirm: onTapReplay,
      cancelLabel: '뒤로가기',
    );
  }
}
