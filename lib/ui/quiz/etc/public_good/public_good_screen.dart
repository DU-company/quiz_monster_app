import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/public_good.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/etc/public_good/public_good_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/public_good/widgets/ballot.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';

class PublicGoodScreen extends ConsumerStatefulWidget {
  const PublicGoodScreen({
    super.key,
    required this.roundId,
    required this.title,
    required this.settings,
  });
  final int roundId;
  final String title;
  final PublicGoodSettings settings;

  @override
  ConsumerState<PublicGoodScreen> createState() =>
      _PublicGoodScreenState();
}

class _PublicGoodScreenState extends ConsumerState<PublicGoodScreen>
    with WidgetsBindingObserver, GameVisibility<PublicGoodScreen> {
  final _clock = GameClock();
  late final _provider = publicGoodProvider((
    roundId: widget.roundId,
    settings: widget.settings,
  ));

  @override
  void dispose() {
    _clock.stop();
    super.dispose();
  }

  @override
  void onGameActivityChanged(bool active) {
    _clock.setActive(active);
    if (!active && ref.exists(_provider)) {
      final state = ref.read(_provider);
      if (state.selected != null) {
        ref.read(_provider.notifier).select(state.cast, null);
      }
    }
  }

  void _reveal() {
    if (!gameActive) return;
    ref.read(_provider.notifier).revealNext();
    final done =
        ref.read(_provider).revealed.length ==
        widget.settings.players;
    _clock.start();
    _clock.at(
      _clock.elapsed + Duration(milliseconds: done ? 950 : 510),
      done ? _finish : _reveal,
    );
  }

  void _finish() {
    if (!gameActive) return;
    final result = ref.read(_provider.notifier).result;
    if (result == null) return;
    _clock.stop();
    if (ref
        .read(quizRoundProvider.notifier)
        .complete(widget.roundId, ballots: result)) {
      context.goNamed(ResultScreen.routeName, extra: widget.roundId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final settings = widget.settings;
    final state = ref.watch(_provider);
    final model = ref.read(_provider.notifier);
    final turn = state.cast;
    final voting = turn < settings.players;
    final ready = state.revealed.isEmpty;
    final last = turn == settings.players - 1;
    final gap = theme.layout.pagePadding;

    final heading = VoteHeading(settings: settings, state: state);
    final body = voting
        ? BallotChoices(
            key: ValueKey(turn),
            settings: settings,
            selected: state.selected,
            onSelect: (choice) {
              if (gameActive) model.select(turn, choice);
            },
          )
        : BallotTally(settings: settings, revealed: state.revealed);
    final PrimaryButton action;
    if (voting) {
      action = PrimaryButton(
        label: last ? '투표 확정' : '투표 확정 · 다음 사람에게',
        onPressed: state.selected == null
            ? null
            : () {
                if (gameActive) model.confirm(turn);
              },
      );
    } else if (ready) {
      action = PrimaryButton(
        label: '개표 시작',
        onPressed: () {
          if (ref.read(_provider).revealed.isEmpty) _reveal();
        },
      );
    } else {
      action = PrimaryButton(label: '결과 바로 보기', onPressed: _finish);
    }

    Widget centered(Widget child) => Center(
      child: SingleChildScrollView(
        key: ValueKey(turn),
        primary: false,
        padding: EdgeInsets.symmetric(
          vertical: 12,
          horizontal: context.isTabletLandscape ? 0 : gap,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: child,
        ),
      ),
    );

    return GameExitScope(
      onOpen: () => setExitDialogVisible(true),
      onCancel: () => setExitDialogVisible(false),
      onConfirm: () {
        _clock.stop();
        ref.read(quizRoundProvider.notifier).exit(widget.roundId);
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
            if (context.isTabletLandscape)
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: SplitLayout.sidebar(
                      left: Padding(
                        padding: EdgeInsets.only(
                          bottom:
                              theme.layout.buttonHeight +
                              theme.layout.gap,
                        ),
                        child: centered(heading),
                      ),
                      scrollRight: false,
                      right: centered(body),
                      rightFooter: action,
                    ),
                  ),
                ),
              )
            else
              QuizDetailLayout(
                body: centered(
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      heading,
                      const SizedBox(height: 28),
                      body,
                    ],
                  ),
                ),
                footer: Center(
                  child: Container(
                    width: 600,
                    padding: EdgeInsets.fromLTRB(gap, 12, gap, 16),
                    child: action,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
