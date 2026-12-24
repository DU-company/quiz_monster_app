import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/error_message_widget.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/result/result_actions.dart';
import 'package:quiz_monster/ui/quiz/result/result_summary.dart';

class ResultScreen extends ConsumerStatefulWidget {
  static String routeName = 'result';
  const ResultScreen({super.key, this.roundId});
  final int? roundId;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  // 재시작 광고 중 화면이 다시 그려져도 직전 결과를 유지한다.
  late final QuizResult? _snapshot = ref
      .read(quizRoundProvider.notifier)
      .resultFor(widget.roundId);

  @override
  Widget build(BuildContext context) {
    final result = _snapshot;
    final missing =
        result == null || result.round.type == QuizType.reaction;
    final theme = ref.watch(themeServiceProvider);
    return GameExitScope.result(
      canOpen: _canClose,
      onConfirm: () => leaveResult(context, ref),
      builder: (requestExit) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: DefaultLayout(
          needPadding: missing,
          needSafeArea: missing,
          child: missing
              ? Center(
                  child: SingleChildScrollView(
                    child: ErrorMessageWidget(
                      message: '퀴즈 결과를 확인할 수 없습니다.\n목록에서 다시 선택해 주세요.',
                      label: '홈으로',
                      onTap: () =>
                          context.goNamed(QuizScreen.routeName),
                    ),
                  ),
                )
              : _resultLayout(result, requestExit, theme),
        ),
      ),
    );
  }

  Widget _resultLayout(
    QuizResult result,
    VoidCallback requestExit,
    AppTheme theme,
  ) {
    final actions = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: theme.layout.pagePadding,
          ),
          child: ResultActions(roundId: result.round.id),
        ),
      ),
    );

    // 상태 표시줄은 빨강, 홈 인디케이터는 목록과 같은 흰색으로 채운다.
    return SafeArea(
      bottom: false,
      child: ColoredBox(
        color: theme.color.canvas,
        child: SafeArea(
          top: false,
          child: AnchoredBannerLayout(
            placement: AdPlacement.resultBanner,
            bannerInset: 8,
            roundId: result.round.id,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ResultSummary(
                    result: result,
                    onClose: requestExit,
                  ),
                ),
                actions,
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _canClose() {
    // 재시작이 확정돼 광고를 기다리는 중에는 이전 결과를 닫지 않는다.
    final active = ref.read(quizRoundProvider);
    return _snapshot == null ||
        active?.entry != GameEntry.replay ||
        active?.id == widget.roundId;
  }
}
