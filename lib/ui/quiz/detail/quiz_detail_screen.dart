import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/error_message_widget.dart';
import 'package:quiz_monster/ui/common/widgets/loading_widget.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_state.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/playable_frame.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_screen.dart';
import 'package:quiz_monster/ui/quiz/etc/public_good/public_good_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';

class QuizDetailScreen extends ConsumerWidget {
  static String get routeName => 'quiz-detail';
  final int qid;
  const QuizDetailScreen(this.qid, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 문항 응답이 카운트다운보다 늦어도 설정 시간이 폐기되지 않게 한다.
    ref.watch(timeViewModelProvider);
    final detailState = ref.watch(quizDetailViewModelProvider(qid));
    final type = detailState is QuizDetailSuccess
        ? detailState.quiz.type
        : null;
    final useCanvas =
        detailState is QuizDetailSuccess &&
        (detailState.items.isNotEmpty ||
            type?.usesLocalContent == true);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: useCanvas
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: DefaultLayout(
        backgroundColor: useCanvas
            ? ref.watch(themeServiceProvider).color.canvas
            : null,
        needPadding: switch (type) {
          QuizType.liar || QuizType.publicGood => false,
          // 가로 파리 세기는 SplitLayout에서 양쪽 패널의 여백을 함께 적용한다.
          QuizType.fly => !context.isTabletLandscape,
          _ => true,
        },
        child: _body(detailState, context, ref),
      ),
    );
  }

  Widget _body(
    QuizDetailState state,
    BuildContext context,
    WidgetRef ref,
  ) {
    if (state is QuizDetailLoading) {
      return LoadingWidget();
    }
    if (state is QuizDetailError) {
      return ErrorMessageWidget(
        message: state.message,
        onTap: () => context.goNamed(QuizScreen.routeName),
        label: '홈으로',
      );
    }
    state as QuizDetailSuccess;
    if (state.quiz.type?.usesLocalContent != true &&
        state.items.isEmpty) {
      return ErrorMessageWidget(
        message: '선택한 조건에 맞는 문항이 없습니다.\n다른 조건으로 다시 시도해 주세요.',
        onTap: () => context.goNamed(QuizScreen.routeName),
        label: '목록으로',
      );
    }
    final type = state.quiz.type;
    if (type != null &&
        (type == QuizType.liar ||
            type == QuizType.pass ||
            type == QuizType.question) &&
        ref.read(quizRoundProvider)?.quizId == qid) {
      // 서버형 문항은 빈 응답·오류를 제외하고 실제 화면 표시 후 기록한다.
      recordPlayableFrame(context, ref, type);
    }
    if (type == QuizType.publicGood) {
      final round = ref.read(quizRoundProvider);
      final settings = round?.publicGood;
      if (round == null || round.quizId != qid || settings == null) {
        return ErrorMessageWidget(
          message: '투표 설정을 확인할 수 없습니다.',
          onTap: () => context.goNamed(QuizScreen.routeName),
          label: '홈으로',
        );
      }
      recordPlayableFrame(context, ref, QuizType.publicGood);
      return PublicGoodScreen(
        key: ValueKey(round.id),
        roundId: round.id,
        settings: settings,
        title: state.quiz.title,
      );
    }
    if (state.quiz.type == QuizType.liar) {
      return LiarGameScreen(
        title: state.quiz.title,
        items: state.items,
      );
    }

    return QuizDetailSuccessView(
      key: type == QuizType.image
          ? ValueKey((
              qid,
              ref.watch(
                quizRoundProvider.select((round) => round?.id),
              ),
            ))
          : null,
      quiz: state.quiz,
      items: state.items,
    );
  }
}
