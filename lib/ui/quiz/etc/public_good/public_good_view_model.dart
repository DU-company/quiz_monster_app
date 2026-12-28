import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/data/models/public_good.dart';

typedef VoteState = ({
  int cast,
  VoteChoice? selected,
  List<VoteChoice> revealed,
});

final publicGoodProvider = NotifierProvider.autoDispose.family(
  (({int roundId, PublicGoodSettings settings}) args) =>
      PublicGoodViewModel(args.settings),
);

class PublicGoodViewModel extends Notifier<VoteState> {
  PublicGoodViewModel(this.settings);

  final PublicGoodSettings settings;
  late BallotBox _box;
  List<VoteChoice> _deck = const [];

  @override
  VoteState build() {
    _box = BallotBox(settings);
    return (cast: 0, selected: null, revealed: const []);
  }

  void select(int turn, VoteChoice? choice) {
    if (turn != state.cast || _box.full) return;
    state = (cast: turn, selected: choice, revealed: const []);
  }

  void confirm(int turn) {
    final choice = state.selected;
    if (_box.full || turn != state.cast || choice == null) return;
    _box = _box.cast(choice);
    if (_box.full) {
      // 번호 공개 여부와 관계없이 투표 순서와 무관한 순서로 개표한다.
      _deck = List.generate(
        _box.total,
        (i) =>
            i < _box.common ? VoteChoice.common : VoteChoice.personal,
      )..shuffle();
    }
    state = (cast: _box.total, selected: null, revealed: const []);
  }

  void revealNext() {
    final index = state.revealed.length;
    if (!_box.full || index >= _deck.length) return;
    state = (
      cast: state.cast,
      selected: null,
      revealed: List.unmodifiable([...state.revealed, _deck[index]]),
    );
  }

  BallotBox? get result => state.revealed.isEmpty ? null : _box;
}
