import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/ad/mini_game_banner_layout.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/mini_game/throw/throw_sound.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/throw/widgets/dice_settings.dart';
import 'package:quiz_monster/ui/mini_game/throw/widgets/throw_painter.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';

class DiceScreen extends _ThrowScreen {
  const DiceScreen({super.key}) : super(ThrowGame.dice);
  static const routeName = 'dice';
}

class YutScreen extends _ThrowScreen {
  const YutScreen({super.key}) : super(ThrowGame.yut);
  static const routeName = 'yut';
}

class _ThrowScreen extends ConsumerStatefulWidget {
  const _ThrowScreen(this.game, {super.key});
  final ThrowGame game;

  @override
  ConsumerState<_ThrowScreen> createState() => _ThrowScreenState();
}

class _ThrowScreenState extends ConsumerState<_ThrowScreen>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        GameVisibility<_ThrowScreen> {
  late final _animation =
      AnimationController(
          vsync: this,
          animationBehavior: AnimationBehavior.preserve,
        )
        ..addListener(_onFrame)
        ..addStatusListener(_finish);
  QuizSound? _sound;
  bool _played = false;
  int? _activeRoll;
  bool _reduced = false;

  void _roll() {
    final provider = throwViewModelProvider(widget.game);
    if (!gameActive || !ref.read(provider.notifier).roll()) return;
    _activeRoll = ref.read(provider).rollId;
    _reduced = MediaQuery.disableAnimationsOf(context);
    _animation.duration = Duration(
      milliseconds: _reduced ? 120 : 1450,
    );
    if (_played) _sound?.stop();
    _played = false;
    _animation.forward(from: 0);
  }

  // 첫 착지는 약 890~960ms다. 프레임이 늦으면 지난 부분을 건너뛴다.
  void _onFrame() {
    if (_activeRoll == null || _played || !gameActive) return;
    final elapsed = _animation.duration! * _animation.value;
    final cue = _reduced
        ? Duration.zero
        : const Duration(milliseconds: 880);
    if (elapsed < cue) return;
    _played = true;
    _sound?.play(elapsed - cue);
  }

  void _finish(AnimationStatus status) {
    final id = _activeRoll;
    if (status != AnimationStatus.completed || id == null) return;
    _activeRoll = null;
    ref.read(throwViewModelProvider(widget.game).notifier).settle(id);
  }

  @override
  void onGameActivityChanged(bool active) {
    if (!active) _sound?.stop();
    if (_activeRoll == null) return;
    if (active) {
      _animation.forward();
    } else {
      _animation.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _sound?.stop();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final game = widget.game;
    _sound = ref.watch(throwSoundProvider(game));
    final dice = game == ThrowGame.dice;
    final state = ref.watch(throwViewModelProvider(game));
    final compact = MediaQuery.sizeOf(context).height < 640;
    final rolling = state.phase == ThrowPhase.rolling;
    final title = dice ? '주사위' : '윷 던지기';
    final resultSize = compact ? 42.0 : 53.0;
    final scaler = MediaQuery.textScalerOf(context);

    Widget resultView() {
      final yut = dice ? null : state.yutResult;
      final result = yut?.label ?? '${state.sum}';
      final details = [
        if (dice && state.faces.length > 1)
          '${state.faces.join(' + ')} = $result',
        if (yut != null) yut.guidance,
        if (yut?.extraTurn ?? false) '한 번 더 던지세요',
      ];
      return Semantics(
        liveRegion: true,
        excludeSemantics: true,
        label: dice && details.isNotEmpty
            ? details.single
            : [result, ...details].join(', '),
        child: Column(
          children: [
            Text(
              result,
              style: (dice ? theme.typo.number : theme.typo.headline1)
                  .copyWith(
                    color: theme.color.primary,
                    fontSize: resultSize,
                    height: 1.25,
                  ),
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                children: [
                  for (final text in details)
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: theme.typo.quizSubtitle.copyWith(
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    final result = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight:
            scaler.scale(resultSize) * 1.25 +
            scaler.scale(15) * 1.4 +
            4,
      ),
      child: state.phase == ThrowPhase.settled ? resultView() : null,
    );
    final board = RepaintBoundary(
      child: CustomPaint(
        size: const Size(390, 150),
        painter: ThrowPainter(
          game,
          state,
          _animation,
          reduced: _reduced,
        ),
      ),
    );
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dice) ...[
          DiceSettings(state: state),
          SizedBox(height: theme.layout.gap),
        ],
        PrimaryButton(
          label: dice ? '굴리기' : '던지기',
          onPressed: rolling ? null : _roll,
        ),
      ],
    );
    final bannerEnabled =
        gameActive && MediaQuery.viewInsetsOf(context).bottom == 0;
    Widget withBanner(Widget child) =>
        MiniGameBannerLayout(enabled: bannerEnabled, child: child);

    return DefaultLayout(
      backgroundColor: theme.color.canvas,
      needPadding: false,
      appBar: sectionAppBar(context, theme, title),
      child: context.isTabletLandscape
          ? SplitLayout.sidebar(
              left: withBanner(board),
              right: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  result,
                  const SizedBox(height: 32),
                  actions,
                ],
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: withBanner(
                  CustomScrollView(
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: theme.layout.gap,
                          ),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            children: [
                              result,
                              Expanded(child: board),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal:
                                      theme.layout.pagePadding,
                                ),
                                child: actions,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
