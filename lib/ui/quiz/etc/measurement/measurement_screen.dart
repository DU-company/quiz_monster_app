import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/exit_dialog.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/playable_frame.dart';
import 'package:quiz_monster/ui/quiz/etc/measurement/measurement_app_bar.dart';
import 'package:quiz_monster/ui/quiz/result/result_actions.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';

/// 측정 게임은 별도 경로를 열지 않고 같은 화면에서 결과와 재시작을 처리한다.
class MeasurementScreen extends ConsumerStatefulWidget {
  const MeasurementScreen({
    super.key,
    required this.type,
    required this.defaultTitle,
    required this.step,
    required this.rounds,
    required this.isComplete,
    required this.onActive,
    required this.onHold,
    required this.onRelease,
    required this.onReplay,
    required this.resultBuilder,
    required this.child,
    this.onPresented,
  });

  final QuizType type;
  final String defaultTitle;
  final int step;
  final int rounds;
  final bool isComplete;
  final ValueChanged<bool> onActive;
  final ValueChanged<int> onHold;
  final ValueChanged<int> onRelease;
  final VoidCallback onReplay;
  final VoidCallback? onPresented;
  final Widget Function(String title, VoidCallback onClose)
  resultBuilder;
  final Widget child;

  @override
  ConsumerState<MeasurementScreen> createState() =>
      _MeasurementScreenState();
}

class _MeasurementScreenState extends ConsumerState<MeasurementScreen>
    with WidgetsBindingObserver, GameVisibility<MeasurementScreen> {
  // 재시작 광고가 닫히기 전까지 측정 기록은 이전 판에 속한다.
  int? _roundId;
  bool _focused = true;

  @override
  void initState() {
    super.initState();
    _roundId = ref.read(quizRoundProvider)?.id;
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.viewId != View.of(context).viewId) return;
    _focused = event.state == ViewFocusState.focused;
    onGameActivityChanged(gameActive);
  }

  @override
  void onGameActivityChanged(bool active) {
    void sync() {
      if (mounted) {
        widget.onActive(gameActive && _focused);
      }
    }

    // 경로 가림은 didChangeDependencies에서 통지되므로 빌드 중 쓰기를 피한다.
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => sync());
    } else {
      sync();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(interstitialAdViewModelProvider.notifier);
    final theme = ref.watch(themeServiceProvider);
    final title =
        ref.watch(selectedQuizProvider)?.title ?? widget.defaultTitle;

    final onPresented = widget.onPresented;
    if (onPresented != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && gameActive && _focused) onPresented();
      });
    }
    if (widget.isComplete) {
      final roundId = _roundId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            ModalRoute.isCurrentOf(context) != true ||
            !widget.isComplete) {
          return;
        }
        // 기록을 그린 프레임에서 결과 표시 통계보다 먼저 완료를 확정한다.
        ref.read(quizRoundProvider.notifier).complete(roundId);
      });
    } else if (widget.step == 1 && gameActive && _focused) {
      recordPlayableFrame(context, ref, widget.type);
    }

    return GameExitScope(
      canOpen: () =>
          !widget.isComplete ||
          ref.read(quizRoundProvider)?.id == _roundId,
      onOpen: () => setExitDialogVisible(true),
      onCancel: () => setExitDialogVisible(false),
      onConfirm: _leave,
      builder: (requestExit) => Listener(
        // 5번째 입력으로 본문이 교체된 뒤에도 같은 Listener에서 손을 뗀다.
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => widget.onHold(event.pointer),
        onPointerUp: (event) => widget.onRelease(event.pointer),
        onPointerCancel: (event) => widget.onRelease(event.pointer),
        child: AnchoredBannerLayout(
          placement: AdPlacement.resultBanner,
          bannerInset: 8,
          roundId: _roundId,
          enabled: widget.isComplete,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isComplete) ...[
                Expanded(
                  child: widget.resultBuilder(title, requestExit),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: theme.layout.pagePadding,
                      ),
                      child: ResultActions(
                        roundId: _roundId,
                        onMeasurementReplay: () {
                          _roundId = ref.read(quizRoundProvider)?.id;
                          widget.onReplay();
                        },
                      ),
                    ),
                  ),
                ),
              ] else ...[
                MeasurementAppBar(
                  title: title,
                  onTapBack: requestExit,
                  step: widget.step,
                  rounds: widget.rounds,
                ),
                Expanded(child: widget.child),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _leave() {
    if (widget.isComplete) {
      leaveResult(context, ref);
      return;
    }
    ref.read(quizRoundProvider.notifier).exit(_roundId);
    context.goNamed(QuizScreen.routeName);
  }
}
