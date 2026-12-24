import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/repositories/quiz_repository.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_view_model.dart';

final liarMaskUrlProvider = Provider(
  (ref) => ref.watch(quizRepositorProvider).liarMaskUrl,
);

final liarCountProvider = NotifierProvider(LiarCountViewModel.new);

class LiarCountViewModel extends Notifier<int> {
  bool _startConfirmed = false;

  @override
  int build() {
    ref.listen(playerViewModelProvider, (_, players) {
      if (state >= players) state = players - 1;
    });
    return 1;
  }

  void setPlayers(int count) {
    if (_startConfirmed) return;
    ref.read(playerViewModelProvider.notifier).setCount(count);
  }

  void setCount(int count) {
    if (_startConfirmed) return;
    state = count.clamp(1, ref.read(playerViewModelProvider) - 1);
  }

  void prepareStart() => _startConfirmed = false;

  void restoreForReplay({required int players, required int liars}) {
    _startConfirmed = true;
    ref.read(playerViewModelProvider.notifier).setCount(players);
    state = liars.clamp(1, ref.read(playerViewModelProvider) - 1);
  }

  void onStart(void Function() onContinue) {
    if (_startConfirmed) return;
    final quiz = ref.read(selectedQuizProvider);
    final players = ref.read(playerViewModelProvider);
    if (quiz == null ||
        quiz.id <= 0 ||
        quiz.type != QuizType.liar ||
        players < PlayerViewModel.minimumPlayers ||
        state < 1 ||
        state >= players) {
      return;
    }
    _startConfirmed = true;
    ref
        .read(quizRoundProvider.notifier)
        .start(
          players: players,
          liars: state,
          onContinue: onContinue,
        );
  }
}

final liarViewModelProvider = Provider.autoDispose<Set<int>>((ref) {
  // 설정이 같아도 새 판에서는 역할을 다시 추첨한다.
  ref.watch(quizRoundProvider.select((round) => round?.id));
  final players = ref.watch(playerViewModelProvider);
  final count = ref.watch(liarCountProvider);
  final indices = List.generate(players, (index) => index)..shuffle();
  return Set.unmodifiable(indices.take(count));
});
