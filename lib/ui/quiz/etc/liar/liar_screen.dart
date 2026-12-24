import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/widgets/liar_body.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/widgets/show_answer_dialog.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_view_model.dart';

class LiarGameScreen extends ConsumerStatefulWidget {
  final String title;
  final List<QuizDetailModel> items;
  const LiarGameScreen({
    super.key,
    required this.title,
    required this.items,
  });

  @override
  ConsumerState<LiarGameScreen> createState() =>
      _LiarGameScreenState();
}

class _LiarGameScreenState extends ConsumerState<LiarGameScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _hideRole);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _hideRole() {
    if (ref.read(currentIndexProvider) <
        ref.read(playerViewModelProvider)) {
      ref.read(showAnswerProvider.notifier).state = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final liarIndices = ref.watch(liarViewModelProvider);
    final players = ref.watch(playerViewModelProvider);
    final index = ref.watch(currentIndexProvider);
    final visible = ref.watch(showAnswerProvider);
    final roundId = ref.read(quizRoundProvider)?.id;
    final discussion = index >= players;
    final canAdvance =
        widget.items.isNotEmpty && (discussion || visible);
    final label = switch ((discussion, visible)) {
      (false, _) => index + 1 == players ? '토론 시작' : '누르고 다음사람에게',
      (true, false) => '라이어 공개',
      (true, true) => '라운드 마치기',
    };

    bool isCurrentTurn() =>
        mounted &&
        ModalRoute.isCurrentOf(context) == true &&
        ref.read(currentIndexProvider) == index &&
        ref.read(showAnswerProvider) == visible &&
        ref.read(quizRoundProvider)?.id == roundId;

    void revealRole() {
      if (discussion ||
          visible ||
          widget.items.isEmpty ||
          !isCurrentTurn()) {
        return;
      }
      ref.read(showAnswerProvider.notifier).state = true;
    }

    void advance() {
      if (!canAdvance || !isCurrentTurn()) return;
      if (discussion) {
        if (!visible) {
          _confirmReveal();
          return;
        }
        final completed = ref
            .read(quizRoundProvider.notifier)
            .complete(
              roundId,
              liarIndices: liarIndices,
              word: widget.items.first.answer,
            );
        if (completed) {
          context.goNamed(ResultScreen.routeName, extra: roundId);
        }
      } else {
        _hideRole();
        ref.read(currentIndexProvider.notifier).state = index + 1;
      }
    }

    return GameExitScope(
      onOpen: _hideRole,
      onConfirm: () {
        ref.read(quizRoundProvider.notifier).exit(roundId);
        ref.read(currentIndexProvider.notifier).state = 0;
        ref.read(showAnswerProvider.notifier).state = false;
        context.goNamed(QuizScreen.routeName);
      },
      builder: (requestExit) {
        final appBar = sectionAppBar(
          context,
          theme,
          widget.title,
          onBack: requestExit,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: appBar.preferredSize.height,
              child: appBar,
            ),
            QuizDetailLayout(
              body: Column(
                children: [
                  LiarBody(
                    playerCount: players,
                    showAnswer: visible,
                    currentIndex: index,
                    liarIndices: liarIndices,
                    items: widget.items,
                    onReveal: revealRole,
                  ),
                ],
              ),
              footer: Padding(
                padding: EdgeInsets.fromLTRB(
                  theme.layout.pagePadding,
                  12,
                  theme.layout.pagePadding,
                  16,
                ),
                child: PrimaryButton(
                  label: label,
                  onPressed: canAdvance ? advance : null,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmReveal() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ShowAnswerDialog(
        showAnswer: () {
          if (ModalRoute.isCurrentOf(context) == true) {
            context.pop(true);
          }
        },
      ),
    );
    if (confirmed == true &&
        mounted &&
        ModalRoute.isCurrentOf(context) == true &&
        ref.read(currentIndexProvider) ==
            ref.read(playerViewModelProvider)) {
      ref.read(showAnswerProvider.notifier).state = true;
    }
  }
}
