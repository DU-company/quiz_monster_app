import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/page_controller_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/service/app_store_service.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/app_update/app_update_view_model.dart';
import 'package:quiz_monster/ui/common/widgets/dialog/base_confirm_dialog.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

void leaveResult(BuildContext context, WidgetRef ref) {
  ref.read(passViewModelProvider.notifier).reset();
  ref.read(quizRoundProvider.notifier).prepare(GameEntry.home);
  context.goNamed(QuizScreen.routeName);
}

class ResultActions extends ConsumerStatefulWidget {
  const ResultActions({super.key, required this.roundId});

  final int? roundId;

  @override
  ConsumerState<ResultActions> createState() => _ResultActionsState();
}

class _ResultActionsState extends ConsumerState<ResultActions> {
  Timer? _reviewTimer;
  bool _pending = false;
  bool get _current =>
      mounted && ModalRoute.isCurrentOf(context) == true;

  @override
  void initState() {
    super.initState();
    final id = widget.roundId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current) return;
      // 결과 화면의 첫 프레임 이후 한 번만 기록한다.
      if (ref.read(quizRoundProvider.notifier).resultViewed(id)) {
        unawaited(_scheduleReview());
      }
    });
  }

  bool _canRequestReview() =>
      _current &&
      !_pending &&
      WidgetsBinding.instance.lifecycleState ==
          AppLifecycleState.resumed &&
      ref.read(quizRoundProvider)?.id == widget.roundId &&
      // 업데이트 안내는 라우터 위에 표시되어 결과 화면이 여전히 현재 경로다.
      (!ref.exists(appUpdateProvider) ||
          !ref.read(appUpdateProvider.notifier).blocksReview) &&
      ref.read(interstitialAdViewModelProvider) !=
          InterstitialStatus.showing;

  Future<void> _scheduleReview() async {
    final store = ref.read(appStoreServiceProvider);
    if (!await store.recordResult() || !_canRequestReview()) return;
    _reviewTimer = Timer(const Duration(seconds: 2), () {
      if (_canRequestReview()) {
        unawaited(store.requestIfEligible(_canRequestReview));
      }
    });
  }

  @override
  void dispose() {
    _reviewTimer?.cancel();
    super.dispose();
  }

  void _replay() {
    if (_pending || !_current) return;
    final rounds = ref.read(quizRoundProvider.notifier);
    final round = rounds.resultFor(widget.roundId)?.round;
    if (round == null) {
      showDialog<void>(
        context: context,
        builder: (dialog) => BaseConfirmDialog(
          title: '설정을 불러올 수 없습니다',
          content: '홈에서 퀴즈를 다시 선택해 주세요.',
          confirmLabel: '홈으로',
          onTapConfirm: () {
            if (ModalRoute.isCurrentOf(dialog) != true) return;
            Navigator.of(dialog).pop();
            leaveResult(context, ref);
          },
        ),
      );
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
      publicGood: round.publicGood,
      onContinue: () {
        if (!_current) return;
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

  @override
  Widget build(BuildContext context) {
    // 결과에서는 다음 시작용 광고만 준비하고, 노출 판단은 시작 확정에 맡긴다.
    ref.watch(interstitialAdViewModelProvider.notifier);
    final edit = ref.watch(
      quizRoundProvider.select(
        (round) => round?.type == QuizType.publicGood,
      ),
    );
    final colors = ref.watch(themeServiceProvider).color;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: edit ? 3 : 2,
            child: PrimaryButton(
              label: edit ? '설정 변경' : '홈으로',
              backgroundColor: colors.mutedSurface,
              foregroundColor: colors.ink,
              onPressed: _pending
                  ? null
                  : () {
                      if (!_pending && _current) {
                        if (edit) {
                          context.goNamed(PlayerScreen.routeName);
                          return;
                        }
                        _pending = true;
                        leaveResult(context, ref);
                      }
                    },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: PrimaryButton(
              label: '다시 한 판',
              onPressed: _pending ? null : _replay,
            ),
          ),
        ],
      ),
    );
  }
}
