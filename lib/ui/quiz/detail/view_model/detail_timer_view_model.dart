import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';

typedef DetailTimerKey = ({int? roundId, bool waitForImage});

final detailTimerViewModelProvider = NotifierProvider.autoDispose
    .family(
      (DetailTimerKey key) => DetailTimerViewModel(key.waitForImage),
    );

class DetailTimerViewModel extends Notifier<int> {
  DetailTimerViewModel(this.waitForImage);

  final bool waitForImage;
  Timer? _timer;

  bool get isRunning => _timer?.isActive ?? false;

  @override
  int build() {
    ref.onDispose(stopTimer);
    final seconds = ref.read(timeViewModelProvider).inSeconds;
    if (!waitForImage && seconds > 0) _schedule();
    return seconds;
  }

  int resetTimer() {
    stopTimer();
    state = ref.read(timeViewModelProvider).inSeconds;
    return state;
  }

  int restartTimer() {
    resetTimer();
    startTimer();
    return state;
  }

  void startTimer() {
    if (isRunning || state <= 0) return;
    _schedule();
  }

  void _schedule() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state == 1) timer.cancel();
      state--;
    });
  }

  void stopTimer() {
    _timer?.cancel();
    _timer = null;
  }
}
