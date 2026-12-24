import 'package:flutter/material.dart';
import 'package:quiz_monster/ui/common/widgets/dialog/base_confirm_dialog.dart';

class ShowAnswerDialog extends StatelessWidget {
  final VoidCallback showAnswer;
  const ShowAnswerDialog({super.key, required this.showAnswer});

  @override
  Widget build(BuildContext context) {
    return BaseConfirmDialog(
      title: '라이어를 공개할까요?',
      content: '지목을 피하거나 지목된 뒤 제시어를 맞히면 라이어 승리.',
      confirmLabel: '공개하기',
      cancelLabel: '토론 계속하기',
      onTapConfirm: showAnswer,
    );
  }
}
