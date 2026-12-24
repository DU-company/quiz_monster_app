import 'package:flutter_riverpod/flutter_riverpod.dart';

final playerViewModelProvider = NotifierProvider(
  () => PlayerViewModel(),
);

class PlayerViewModel extends Notifier<int> {
  static const minimumPlayers = 3;
  static const maximumPlayers = 30;

  @override
  int build() {
    return minimumPlayers;
  }

  void increasePlayer() {
    if (state < maximumPlayers) state++;
  }

  void restoreCount(int players) {
    state = players.clamp(minimumPlayers, maximumPlayers);
  }

  void decreasePlayer() {
    if (state <= minimumPlayers) return;
    state--;
  }
}
