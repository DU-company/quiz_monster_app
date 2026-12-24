import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_start_statistics_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

typedef QuizRound = ({
  int id,
  int quizId,
  QuizType type,
  GameEntry entry,
  int? level,
  Duration? duration,
  int? passes,
  int? players,
  int? liars,
});

final quizRoundProvider = NotifierProvider(QuizRoundController.new);

class QuizRoundController extends Notifier<QuizRound?> {
  int _lastId = 0;
  GameEntry _entry = GameEntry.home;
  bool _continued = false;
  bool _playable = false;
  bool _exited = false;
  final _displayedImages = <int>{};

  int get displayedImageCount => _displayedImages.length;

  @override
  QuizRound? build() => null;

  void prepare(GameEntry entry) {
    _entry = entry;
    _displayedImages.clear();
    state = null;
  }

  void start({
    required void Function() onContinue,
    Duration? duration,
    int? passes,
    int? players,
    int? liars,
    bool replay = false,
  }) {
    if (state != null && !_continued && !_exited) return;
    final quiz = ref.read(selectedQuizProvider);
    final type = quiz?.type;
    if (quiz == null || quiz.id <= 0 || type == null) return;

    final round = (
      id: ++_lastId,
      quizId: quiz.id,
      type: type,
      entry: replay ? GameEntry.replay : _entry,
      level: ref.read(levelProvider),
      duration: duration,
      passes: passes,
      players: players,
      liars: liars,
    );
    _continued = _playable = _exited = false;
    _displayedImages.clear();
    state = round;

    // 기존 일별 통계와 신규 이벤트는 각각 한 번만 전송한다.
    ref
        .read(quizStartStatisticsProvider.notifier)
        .recordSelectedQuiz();
    // 신규 통계는 광고 생략·표시 여부와 무관하게 시작 확정 시점에 기록한다.
    ref
        .read(monetizationRecorderProvider)
        .game(
          GameEvent.startConfirmed,
          roundId: round.id,
          type: type,
          entry: round.entry,
        );

    void proceed() {
      if (!ref.mounted ||
          state?.id != round.id ||
          _continued ||
          _exited ||
          ref.read(selectedQuizProvider)?.id != round.quizId) {
        return;
      }
      _continued = true;
      onContinue();
    }

    ref
        .read(interstitialAdViewModelProvider.notifier)
        .showBeforeStart(roundId: round.id, onContinue: proceed);
  }

  void imageDisplayed(int roundId, int index) {
    if (state?.id != roundId ||
        state?.type != QuizType.image ||
        !_continued ||
        _exited ||
        index < 0) {
      return;
    }
    if (!_displayedImages.add(index)) return;
    // 실패나 미리 읽은 이웃을 제외하고 첫 표시만 시작 통계에 반영한다.
    playable(roundId);
  }

  // 첫 조작 화면 통계는 뒤늦게 그려진 이전 판을 제외한다.
  void playable(int roundId) {
    final round = state;
    if (round == null ||
        round.id != roundId ||
        !_continued ||
        _playable ||
        _exited) {
      return;
    }
    _playable = true;
    // 실제로 표시된 첫 단계만 기록한다.
    ref
        .read(monetizationRecorderProvider)
        .game(
          GameEvent.playable,
          roundId: round.id,
          type: round.type,
        );
  }

  // 명시적 중도 종료만 집계한다.
  void exit(int? roundId) {
    final round = state;
    if (round == null || round.id != roundId || _exited) return;
    _exited = true;
    // 결과 닫힘이나 화면 폐기는 호출 대상에서 제외한다.
    ref
        .read(monetizationRecorderProvider)
        .game(
          GameEvent.exit,
          roundId: round.id,
          type: round.type,
          exitReason: ExitReason.user,
        );
  }
}
