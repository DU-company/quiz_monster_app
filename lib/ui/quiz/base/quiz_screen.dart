import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/ad_count_provider.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/error_message_widget.dart';
import 'package:quiz_monster/ui/common/widgets/loading_widget.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_success_view.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';

class QuizScreen extends ConsumerStatefulWidget {
  static String get routeName => 'quiz';
  const QuizScreen({super.key, this.candidate});
  final QuizModel? candidate;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  @override
  void initState() {
    super.initState();
    final quiz = widget.candidate;
    if (quiz == null || quiz.type == null || quiz.id <= 0) return;
    // 후보 선택은 기존 시작 안내까지만 연다. 취소하면 목록에 머문다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      showDialog(
        context: context,
        builder: (_) => StartQuizDialog(
          model: quiz,
          entry: GameEntry.recommendation,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final quizState = ref.watch(quizViewModelProvider);
    final theme = ref.read(themeServiceProvider);
    if (quizState is PaginationSuccess &&
        quizState.items.isNotEmpty) {
      // 카운트다운과 같은 가용 너비로 미리 준비하고 홈에는 붙이지 않는다.
      final screenWidth = MediaQuery.sizeOf(context).width;
      final width =
          screenWidth.clamp(0, Breakpoints.desktop) -
          MediaQuery.paddingOf(context).horizontal;
      ref.watch(
        bannerAdViewModelProvider((
          placement: AdPlacement.countdownBanner,
          width: width.floor(),
          roundId: null,
        )).notifier,
      );
    }
    ref.watch(adCountProvider.notifier);
    ref.watch(interstitialAdViewModelProvider.notifier);

    return DefaultLayout(
      needWillPopScope: true,
      needPadding: false,
      needSafeArea: false,
      backgroundColor: quizState is PaginationSuccess
          ? theme.color.onPrimary
          : theme.color.primary,
      child: _body(quizState, ref),
    );
  }

  Widget _body(PaginationState state, WidgetRef ref) {
    if (state is PaginationLoading) {
      return LoadingWidget();
    }
    if (state is PaginationError) {
      return ErrorMessageWidget(
        message: state.message,
        onTap: () =>
            ref.read(quizViewModelProvider.notifier).getQuizList(),
        label: '다시시도',
      );
    }

    state as PaginationSuccess<QuizModel>;
    return QuizSuccessView(state.items);
  }
}
