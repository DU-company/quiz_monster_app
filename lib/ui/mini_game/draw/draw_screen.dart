import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/ad/mini_game_banner_layout.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/mini_game/draw/draw_sound.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/ball_machine.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/ball_physics.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_controls.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_editor_sheet.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/draw_side_panel.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_board.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_motion.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';

class WheelScreen extends _DrawScreen {
  const WheelScreen({super.key}) : super(DrawGame.wheel);
  static const routeName = 'wheel';
}

class BallDrawScreen extends _DrawScreen {
  const BallDrawScreen({super.key}) : super(DrawGame.balls);
  static const routeName = 'balls';
}

const _reducedDuration = Duration(milliseconds: 120);

class _DrawScreen extends ConsumerStatefulWidget {
  const _DrawScreen(this.game, {super.key});
  final DrawGame game;
  @override
  ConsumerState<_DrawScreen> createState() => _DrawScreenState();
}

class _DrawScreenState extends ConsumerState<_DrawScreen>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        GameVisibility<_DrawScreen> {
  late final _animation =
      AnimationController(
          vsync: this,
          animationBehavior: AnimationBehavior.preserve,
        )
        ..addListener(_tick)
        ..addStatusListener(_finish);
  final _scroll = ScrollController();
  QuizSound? _sound;
  int _lastHit = 0;
  int? _runId;
  WheelSpin? _spin;
  bool _reduced = false;
  final _machineKey = GlobalKey();
  bool _editing = false;
  bool _weights = false;

  Future<void> _edit() async {
    if (!gameActive ||
        _editing ||
        ref.read(drawViewModelProvider(widget.game)).phase ==
            DrawPhase.running) {
      return;
    }
    setState(() => _editing = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: ref.read(themeServiceProvider).color.canvas,
        barrierColor: Colors.black.withValues(alpha: .24),
        builder: (_) => DrawEditorSheet(
          game: widget.game,
          onTabChanged: (weights) {
            if (mounted) setState(() => _weights = weights);
          },
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _editing = false;
          _weights = false;
        });
      }
    }
  }

  void _start() {
    if (!gameActive) return;
    FocusScope.of(context).unfocus();
    // 큰 글자로 설정을 스크롤했어도 추첨 결과가 화면에 보이게 한다.
    if (_scroll.hasClients && _scroll.offset != 0) _scroll.jumpTo(0);
    final provider = drawViewModelProvider(widget.game);
    final state = ref.read(provider);
    final model = ref.read(provider.notifier);
    if (state.exhausted) {
      model.reset();
      return;
    }
    if (!model.start()) return;
    final active = ref.read(provider);
    _runId = active.runId;
    if (widget.game == DrawGame.wheel) {
      _spin = WheelSpin(
        random: ref.read(wheelMotionRandomProvider),
        layout: WheelLayout(active.multipliers),
        winner: active.winnerId!,
        previousAngle: state.winnerId == null ? 0 : _spin?.end ?? 0,
      );
    }
    _reduced = MediaQuery.disableAnimationsOf(context);
    _lastHit = 0;
    _animation.duration = _reduced
        ? _reducedDuration
        : _spin?.duration ?? BallField.duration;
    _animation.forward(from: 0);
    if (_spin == null) {
      _playBallSound();
    } else if (_reduced) {
      _sound?.play(Duration.zero);
    }
  }

  void _playBallSound() {
    // 동작 줄이기와 일시 정지 복귀 시에도 남은 애니메이션 길이만큼 착지음 앞에서 시작한다.
    final remaining = _animation.duration! * (1 - _animation.value);
    _sound?.play(BallField.duration - remaining);
  }

  void _tick() {
    final spin = _spin;
    if (spin == null || _reduced || _runId == null || !gameActive) {
      return;
    }
    final hits = spin.hitsAt(_animation.value);
    // 프레임을 건너뛰어도 지나간 틱을 한꺼번에 재생하지 않는다.
    if (hits > _lastHit) {
      _lastHit = hits;
      _sound?.play(Duration.zero);
    }
  }

  void _finish(AnimationStatus status) {
    final id = _runId;
    if (status != AnimationStatus.completed || id == null) return;
    _runId = null;
    if (_spin != null) _sound?.stop();
    ref.read(drawViewModelProvider(widget.game).notifier).settle(id);
  }

  @override
  void onGameActivityChanged(bool active) {
    if (!active) {
      if (_runId != null) _animation.stop(canceled: false);
      if (_runId != null || widget.game == DrawGame.balls) {
        _sound?.stop();
      }
    } else if (_runId != null) {
      _animation.forward();
      if (_spin == null) _playBallSound();
    }
  }

  @override
  void dispose() {
    _sound?.stop();
    _scroll.dispose();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final wheel = game == DrawGame.wheel;
    final theme = ref.watch(themeServiceProvider);
    _sound = ref.watch(drawSoundProvider(game));
    final state = ref.watch(drawViewModelProvider(game));
    final running = state.phase == DrawPhase.running;
    final compact = MediaQuery.sizeOf(context).height < 680;
    final empty = state.entries.isEmpty;
    final resultSize = compact ? 26.0 : 32.0;
    // 추첨이 끝나도 판과 추첨통이 위아래로 이동하지 않게 한다.
    final result = SizedBox(
      height:
          MediaQuery.textScalerOf(context).scale(resultSize) * 1.3,
      child: state.phase == DrawPhase.settled
          ? Semantics(
              liveRegion: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  state.display(state.winnerId!),
                  style: theme.typo.headline1.copyWith(
                    color: theme.color.primary,
                    fontSize: resultSize,
                  ),
                ),
              ),
            )
          : null,
    );

    final machine = wheel
        ? WheelBoard(
            layout: WheelLayout(state.multipliers),
            labels: state.labels,
            spin: _editing || state.winnerId == null ? null : _spin,
            animation: _animation,
            running: running,
            reduced: _reduced,
          )
        : BallMachine(
            key: _machineKey,
            labels: state.labels,
            candidates: state.candidates,
            winnerId: state.winnerId,
            animation: _animation,
            running: running,
            reduced: _reduced,
            runId: state.runId,
          );
    final action = PrimaryButton(
      label: empty
          ? (wheel ? '항목 입력' : '이름 입력')
          : wheel
          ? '돌림판 돌리기'
          : state.exhausted
          ? '처음부터 다시 뽑기'
          : '공 뽑기',
      onPressed: running
          ? null
          : empty
          ? _edit
          : _start,
    );
    final wide = context.isTabletLandscape && !_editing;
    final bannerEnabled =
        gameActive && MediaQuery.viewInsetsOf(context).bottom == 0;
    Widget withBanner(Widget child) =>
        MiniGameBannerLayout(enabled: bannerEnabled, child: child);

    return DefaultLayout(
      needPadding: false,
      backgroundColor: theme.color.canvas,
      appBar:
          _editing &&
              MediaQuery.sizeOf(context).height -
                      MediaQuery.viewInsetsOf(context).bottom <
                  450
          ? null
          : sectionAppBar(context, theme, wheel ? '돌림판' : '추첨볼'),
      child: wide
          ? SplitLayout.sidebar(
              left: withBanner(
                Column(
                  children: [
                    if (!empty) result,
                    Expanded(child: RepaintBoundary(child: machine)),
                  ],
                ),
              ),
              scrollRight: false,
              right: DrawSidePanel(
                game: game,
                state: state,
                onStart: _start,
                action: action,
              ),
            )
          : _editing
          ? Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                6,
                12,
                drawSheetHeight(
                      context,
                      _weights,
                      state.entries.length,
                    ) +
                    6,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: machine,
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: withBanner(
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: theme.layout.pagePadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: CustomScrollView(
                            controller: _scroll,
                            slivers: [
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (!empty) result,
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: compact ? 6 : 16,
                                        ),
                                        child: SizedBox(
                                          height: compact ? 176 : 225,
                                          child: RepaintBoundary(
                                            child: machine,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (!empty)
                                      DrawControls(
                                        game: game,
                                        state: state,
                                        onEdit: _edit,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: theme.layout.gap,
                          ),
                          child: action,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
