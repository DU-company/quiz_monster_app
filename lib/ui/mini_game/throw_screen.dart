import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/mini_game/throw_model.dart';
import 'package:quiz_monster/ui/mini_game/throw_painter.dart';
import 'package:quiz_monster/ui/mini_game/throw_sound.dart';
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
    final provider = throwModelProvider(widget.game);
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
    ref.read(throwModelProvider(widget.game).notifier).settle(id);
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
    final state = ref.watch(throwModelProvider(game));
    final compact = MediaQuery.sizeOf(context).height < 640;
    final count = state.faces.length;
    final settled = state.phase == ThrowPhase.settled;
    final rolling = state.phase == ThrowPhase.rolling;
    final title = dice ? '주사위' : '윷 던지기';
    final subtitle = dice
        ? '주사위 $count개'
        : settled
        ? state.yutResult.guidance
        : '윷 4개';
    final result = switch (state.phase) {
      ThrowPhase.ready => '준비',
      ThrowPhase.rolling => '···',
      ThrowPhase.settled =>
        dice ? '${state.sum}' : state.yutResult.label,
    };
    final hint = switch (state.phase) {
      ThrowPhase.ready => dice ? '주사위를 굴려 보세요' : '윷을 던져 보세요',
      ThrowPhase.rolling => dice ? '굴리는 중' : '던지는 중',
      ThrowPhase.settled when dice =>
        count == 1
            ? '나온 눈의 수'
            : '${state.faces.join(' + ')} = ${state.sum}',
      ThrowPhase.settled =>
        state.yutResult.extraTurn
            ? '한 번 더 던지세요'
            : '윷이나 모가 나오면 한 번 더 던져요',
    };
    final small = theme.typo.quizSubtitle.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w500,
    );
    return DefaultLayout(
      backgroundColor: theme.color.canvas,
      needPadding: false,
      appBar: sectionAppBar(context, theme, title),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: theme.layout.gap,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: compact ? 0 : 12),
                      Semantics(
                        liveRegion: settled,
                        excludeSemantics: true,
                        label: rolling
                            ? hint
                            : '$subtitle, $result, $hint',
                        child: Column(
                          children: [
                            Text(subtitle, style: small),
                            const SizedBox(height: 5),
                            Text(
                              result,
                              style:
                                  (dice && settled
                                          ? theme.typo.number
                                          : theme.typo.headline1)
                                      .copyWith(
                                        color: theme.color.ink,
                                        fontSize: compact ? 42 : 53,
                                        height: 1.25,
                                      ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: const Size(390, 150),
                            painter: ThrowPainter(
                              game,
                              state,
                              _animation,
                              reduced: _reduced,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: theme.layout.pagePadding,
                        ),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.stretch,
                          children: [
                            ExcludeSemantics(
                              child: Text(
                                hint,
                                style: small,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            SizedBox(height: compact ? 12 : 24),
                            _ThrowSettings(game: game, state: state),
                            SizedBox(height: theme.layout.gap),
                            PrimaryButton(
                              label: dice ? '굴리기' : '던지기',
                              onPressed: rolling ? null : _roll,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThrowSettings extends ConsumerWidget {
  const _ThrowSettings({required this.game, required this.state});
  final ThrowGame game;
  final ThrowState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final model = ref.read(throwModelProvider(game).notifier);
    final dice = game == ThrowGame.dice;
    final enabled = state.phase != ThrowPhase.rolling;
    final count = state.faces.length;
    final style = theme.typo.quizTitle.copyWith(fontSize: 16);
    Widget step(int delta) {
      final next = count + delta;
      return IconButton(
        tooltip: delta < 0 ? '주사위 줄이기' : '주사위 늘리기',
        style: IconButton.styleFrom(
          backgroundColor: colors.canvas,
          foregroundColor: colors.ink,
          disabledForegroundColor: colors.inactive,
          side: BorderSide(color: colors.divider),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          minimumSize: Size.square(theme.layout.touchTarget),
        ),
        onPressed: enabled && next >= 1 && next <= 6
            ? () => model.setCount(next)
            : null,
        icon: Icon(delta < 0 ? Icons.remove : Icons.add, size: 20),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: colors.mutedSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        spacing: 6,
        children: [
          Text(dice ? '주사위 개수' : '빽도 사용', style: style),
          if (dice)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                step(-1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('$count개', style: theme.typo.quizTitle),
                ),
                step(1),
              ],
            )
          else
            Semantics(
              label: '빽도 사용',
              child: Switch.adaptive(
                value: state.backDo,
                activeTrackColor: colors.primary,
                onChanged: enabled ? model.setBackDo : null,
              ),
            ),
        ],
      ),
    );
  }
}
