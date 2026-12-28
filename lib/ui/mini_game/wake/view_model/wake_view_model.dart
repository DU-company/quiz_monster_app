import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_start_statistics_provider.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';

final wakeRandomProvider = Provider<Random>((ref) => Random());
final wakeViewModelProvider = NotifierProvider.autoDispose(
  WakeViewModel.new,
);

class WakeState {
  const WakeState({this.pressed = const {}, this.trigger});

  static const count = 12;
  final Set<int> pressed;
  final int? trigger;

  bool get awake => trigger != null;
  int get remaining => count - pressed.length;
}

class WakeViewModel extends Notifier<WakeState> {
  late int _trap;

  @override
  WakeState build() => _newRound();

  WakeState _newRound() {
    _trap = ref.read(wakeRandomProvider).nextInt(WakeState.count);
    return const WakeState();
  }

  void reset() {
    if (ref.mounted) state = _newRound();
  }

  bool press(int index) {
    if (!ref.mounted ||
        state.awake ||
        index < 0 ||
        index >= WakeState.count ||
        state.pressed.contains(index)) {
      return false;
    }
    state = WakeState(
      pressed: Set.unmodifiable({...state.pressed, index}),
      trigger: index == _trap ? index : null,
    );
    if (state.pressed.length == 1) {
      ref
          .read(quizStartStatisticsProvider.notifier)
          .recordMiniGameStart(MiniGameKey.wake);
    }
    return true;
  }
}
