import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/page_controller_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/time/quiz_start_button.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

void leaveResult(
  BuildContext context,
  WidgetRef ref, {
  QuizModel? candidate,
}) {
  ref.read(passViewModelProvider.notifier).reset();
  ref.read(quizRoundProvider.notifier).prepare(GameEntry.home);
  context.goNamed(QuizScreen.routeName, extra: candidate);
}

class ResultActions extends ConsumerStatefulWidget {
  const ResultActions({
    super.key,
    required this.roundId,
    this.onReactionReplay,
  });

  final int? roundId;
  final VoidCallback? onReactionReplay;

  @override
  ConsumerState<ResultActions> createState() => _ResultActionsState();
}

class _ResultActionsState extends ConsumerState<ResultActions> {
  bool _pending = false;
  bool get _current =>
      mounted && ModalRoute.isCurrentOf(context) == true;

  @override
  void initState() {
    super.initState();
    final id = widget.roundId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current) return;
      // 평균 화면과 별도 결과 경로 모두 첫 프레임 이후 한 번만 기록한다.
      ref.read(quizRoundProvider.notifier).resultViewed(id);
    });
  }

  void _replay() {
    if (_pending || !_current) return;
    final rounds = ref.read(quizRoundProvider.notifier);
    final round = rounds.resultFor(widget.roundId)?.round;
    if (round == null ||
        (round.type == QuizType.reaction &&
            widget.onReactionReplay == null)) {
      leaveResult(context, ref);
      return;
    }
    setState(() => _pending = true);
    ref.read(levelProvider.notifier).state = round.level;
    rounds.start(
      replay: true,
      duration: round.duration,
      passes: round.passes,
      players: round.players,
      liars: round.liars,
      onContinue: () {
        if (!_current) return;
        if (round.type == QuizType.reaction) {
          widget.onReactionReplay!();
          return;
        }
        ref.read(currentIndexProvider.notifier).state = 0;
        ref.invalidate(showAnswerProvider);
        ref.invalidate(pageControllerProvider);
        if (round.type == QuizType.pass) {
          ref
              .read(passViewModelProvider.notifier)
              .resetForRound(round.passes!);
        }
        if (round.type == QuizType.liar) {
          ref
              .read(liarCountProvider.notifier)
              .restoreForReplay(
                players: round.players!,
                liars: round.liars!,
              );
        }
        ref.invalidate(timeViewModelProvider);
        context.goNamed(TimeCountScreen.routeName);
      },
    );
  }

  Future<void> _choose() async {
    if (_pending || !_current) return;
    final round = ref
        .read(quizRoundProvider.notifier)
        .resultFor(widget.roundId)
        ?.round;
    final list = ref.read(quizViewModelProvider);
    final candidates = list is PaginationSuccess<QuizModel>
        ? list.items
              .where(
                (q) =>
                    q.type != null &&
                    q.id > 0 &&
                    q.id != round?.quizId,
              )
              .toList()
        : <QuizModel>[];
    if (round == null || candidates.isEmpty) {
      _pending = true;
      leaveResult(context, ref);
      return;
    }
    setState(() => _pending = true);
    final chosen = await showModalBottomSheet<QuizModel>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(title: Text('다른 퀴즈 고르기')),
          for (final quiz in candidates)
            ListTile(
              title: Text(quiz.title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                if (ModalRoute.isCurrentOf(sheet) == true) {
                  Navigator.of(sheet).pop(quiz);
                }
              },
            ),
        ],
      ),
    );
    if (!mounted || !_current) return;
    if (chosen == null) {
      setState(() => _pending = false);
    } else {
      leaveResult(context, ref, candidate: chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 결과에서는 다음 시작용 광고만 준비하고, 노출 판단은 시작 확정에 맡긴다.
    ref.watch(interstitialAdViewModelProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StartAdNotice(),
        PrimaryButton(
          label: '한 판 더',
          onPressed: _pending ? null : _replay,
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: _pending ? null : _choose,
          child: const Text('다른 퀴즈 고르기'),
        ),
        TextButton(
          onPressed: _pending
              ? null
              : () {
                  if (!_pending && _current) {
                    _pending = true;
                    leaveResult(context, ref);
                  }
                },
          child: const Text('홈으로'),
        ),
      ],
    );
  }
}
