import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_start_statistics_provider.dart';
import 'package:quiz_monster/data/models/mini_game_key.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_settings_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/wheel_weights.dart';

final drawRandomProvider = Provider<Random>((ref) => Random());
final drawViewModelProvider = NotifierProvider.autoDispose.family(
  DrawViewModel.new,
);

class DrawViewModel extends Notifier<DrawState> {
  DrawViewModel(this.game);
  final DrawGame game;

  @override
  DrawState build() {
    // 화면에 진입할 때만 읽는다. 새 화면은 목록과 배수만 이어받는다.
    final settings = ref.read(drawSettingsProvider(game));
    return DrawState(
      entries: settings.entries,
      multipliers: settings.multipliers,
    );
  }

  bool get _canEdit =>
      ref.mounted && state.phase != DrawPhase.running;

  void setEntries(List<String> entries, {List<int>? multipliers}) {
    if (!_canEdit) return;
    final parsed = validateDrawEntries(game, entries);
    if (parsed.error != null) return;
    List<int> weights = const [];
    if (game == DrawGame.wheel) {
      weights =
          multipliers ??
          (state.multipliers.length == entries.length
              ? state.multipliers
              : List.filled(entries.length, 1));
      if (!WheelWeights.valid(weights, entries.length)) return;
    }
    if (listEquals(state.entries, parsed.entries) &&
        listEquals(state.multipliers, weights)) {
      return;
    }
    state = DrawState(
      entries: parsed.entries,
      runId: state.runId,
      multipliers: List.unmodifiable(weights),
    );
    ref.read(drawSettingsProvider(game).notifier).update((
      entries: state.entries,
      multipliers: state.multipliers,
    ));
  }

  void reset() {
    if (!_canEdit) return;
    state = DrawState(
      entries: state.entries,
      multipliers: state.multipliers,
      runId: state.runId,
    );
  }

  bool start() {
    if (!_canEdit || state.candidates.isEmpty) return false;
    final candidates = state.candidates;
    final random = ref.read(drawRandomProvider);
    final weights = state.multipliers;
    final index = game == DrawGame.balls
        ? random.nextInt(candidates.length)
        : WheelWeights.pick(
            weights,
            random.nextInt(WheelWeights.total(weights)),
          );
    state = DrawState(
      entries: state.entries,
      multipliers: state.multipliers,
      history: state.history,
      phase: DrawPhase.running,
      runId: state.runId + 1,
      winnerId: candidates[index],
    );
    ref
        .read(quizStartStatisticsProvider.notifier)
        .recordMiniGameStart(switch (game) {
          DrawGame.wheel => MiniGameKey.wheel,
          DrawGame.balls => MiniGameKey.balls,
        });
    return true;
  }

  // 연출이 끝나기 전까지는 당첨 공을 통 안에 두고 내역에도 넣지 않는다.
  void settle(int runId) {
    if (!ref.mounted ||
        state.phase != DrawPhase.running ||
        state.runId != runId) {
      return;
    }
    state = DrawState(
      entries: state.entries,
      multipliers: state.multipliers,
      runId: runId,
      winnerId: state.winnerId,
      phase: DrawPhase.settled,
      history: game == DrawGame.balls
          ? List<int>.unmodifiable([
              ...state.history,
              state.winnerId!,
            ])
          : const [],
    );
  }
}
