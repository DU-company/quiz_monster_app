import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/ad/mini_game_banner_layout.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/mini_game_layout.dart';
import 'package:quiz_monster/ui/mini_game/wake/view_model/wake_view_model.dart';
import 'package:quiz_monster/ui/mini_game/wake/wake_sound.dart';
import 'package:quiz_monster/ui/mini_game/wake/widgets/wake_board.dart';
import 'package:quiz_monster/ui/quiz/timing/game_visibility.dart';

class WakeScreen extends ConsumerStatefulWidget {
  const WakeScreen({super.key});
  static const routeName = 'wake';

  @override
  ConsumerState<WakeScreen> createState() => _WakeScreenState();
}

class _WakeScreenState extends ConsumerState<WakeScreen>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        GameVisibility<WakeScreen> {
  late final _motion = AnimationController(vsync: this);
  WakeSounds? _sounds;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_sounds == null) {
      _reduced = reduced;
      _sounds = ref.read(wakeSoundProvider);
      if (gameActive) _startSleep();
    } else if (_reduced != reduced) {
      _reduced = reduced;
      if (gameActive) {
        _animate(ref.read(wakeViewModelProvider).awake);
      }
    }
  }

  void _animate(bool awake) {
    if (_reduced) {
      _motion.value = awake ? 1 : .17;
    } else if (awake) {
      _motion.duration = const Duration(milliseconds: 440);
      _motion.forward(from: 0);
    } else {
      _motion.repeat(period: sleepCycle);
    }
  }

  void _startSleep() {
    if (ref.read(wakeViewModelProvider).awake) {
      _motion.value = 1;
      return;
    }
    _motion.reset();
    _animate(false);
    _sounds?.snore.play(Duration.zero);
  }

  void _stopSounds() {
    _sounds?.snore.stop();
    _sounds?.click.stop();
  }

  @override
  void onGameActivityChanged(bool active) {
    if (active) {
      _startSleep();
    } else {
      _motion.stop();
      _stopSounds();
    }
  }

  void _press(int index) {
    if (!gameActive ||
        !ref.read(wakeViewModelProvider.notifier).press(index)) {
      return;
    }
    if (ref.read(wakeViewModelProvider).awake) {
      _sounds?.snore.stop();
      _animate(true);
    }
    _sounds?.click.play(Duration.zero);
  }

  void _reset() {
    if (!gameActive) return;
    ref.read(wakeViewModelProvider.notifier).reset();
    _stopSounds();
    _startSleep();
  }

  @override
  void dispose() {
    _stopSounds();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _sounds = ref.watch(wakeSoundProvider);
    final state = ref.watch(wakeViewModelProvider);
    final theme = ref.watch(themeServiceProvider);
    final wide = context.isTabletLandscape;
    final gap = theme.layout.pagePadding;
    final board = WakeBoard(
      state: state,
      motion: _motion,
      onPress: _press,
    );
    final message = Semantics(
      liveRegion: true,
      child: Text(
        state.awake
            ? '퀴몬을 깨웠다!'
            : state.pressed.isEmpty
            ? '한 명씩 하나만! 깨우면 패배'
            : '남은 버튼 ${state.remaining}개',
        textAlign: wide ? TextAlign.start : TextAlign.center,
        style: theme.typo.quizTitle.copyWith(
          fontSize: state.awake || wide ? 19 : 16,
          color: state.awake ? theme.color.primary : theme.color.ink,
        ),
      ),
    );
    final action = PrimaryButton(
      label: state.awake ? '다시 한 판' : '다시 시작',
      backgroundColor: state.awake
          ? theme.color.primary
          : theme.color.mutedSurface,
      foregroundColor: state.awake
          ? theme.color.onPrimary
          : theme.color.ink,
      onPressed: _reset,
    );
    return MiniGameLayout(
      title: '퀴몬 깨우기',
      child: wide
          ? SplitLayout.sidebar(
              left: MiniGameBannerLayout(child: board),
              right: message,
              rightFooter: action,
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: MiniGameBannerLayout(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: gap,
                      vertical: theme.layout.gap,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: board),
                        message,
                        SizedBox(height: gap),
                        action,
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
