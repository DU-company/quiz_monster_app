import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';

// 화면에 실제 그려진 판과 현재 판이 일치할 때만 첫 조작 통계를 전달한다.
void recordPlayableFrame(
  BuildContext context,
  WidgetRef ref,
  QuizType type,
) {
  final round = ref.read(quizRoundProvider);
  if (round == null || round.type != type) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    // 위젯 재생성과 단계 이동의 중복 기록은 판 단위로 차단한다.
    ref.read(quizRoundProvider.notifier).playable(round.id);
  });
}
