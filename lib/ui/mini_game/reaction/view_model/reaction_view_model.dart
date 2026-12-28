import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_start_statistics_provider.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_measurement.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_state.dart';

final reactionViewModelProvider = NotifierProvider.autoDispose(
  ReactionViewModel.new,
);

class ReactionViewModel extends Notifier<ReactionState> {
  late ReactionMeasurement _game;

  @override
  ReactionState build() {
    _game = ReactionMeasurement(
      onChanged: () => state = ReactionState.from(_game),
    );
    ref.onDispose(_game.dispose);
    _game.next();
    _recordStart();
    return state;
  }

  void _recordStart() => ref
      .read(quizStartStatisticsProvider.notifier)
      .recordMiniGameStart(MiniGameKey.reaction);

  void setActive(bool active) => _game.setActive(active);
  void signalPresented(int attempt) => _game.signalPresented(attempt);
  void pointerDown(int pointer) => _game.pointerDown(pointer);
  void hold(int pointer) => _game.hold(pointer);
  void release(int pointer) => _game.release(pointer);
  void onTapNext() => _game.next();

  void resetScreen() {
    if (!state.isComplete) return;
    _game.restart();
    _recordStart();
  }
}
