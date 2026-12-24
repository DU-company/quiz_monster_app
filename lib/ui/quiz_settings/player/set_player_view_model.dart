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

  void setCount(int players) {
    state = players.clamp(minimumPlayers, maximumPlayers);
  }
}
