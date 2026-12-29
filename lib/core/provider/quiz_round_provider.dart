import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_start_statistics_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/public_good.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_state.dart';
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
  PublicGoodSettings? publicGood,
});

extension RoundSettings on QuizRound {
  bool get hasSettings {
    final timed = (duration?.inSeconds ?? 0) >= 3;
    return switch (type) {
      QuizType.image || QuizType.question || QuizType.fly =>
        timed && (level == null || (level! >= 1 && level! <= 3)),
      QuizType.pass =>
        timed && passes != null && passes! >= 0 && passes! <= 9,
      QuizType.publicGood =>
        publicGood?.isValid == true && players == publicGood!.players,
      QuizType.liar =>
        players != null &&
            players! >= 3 &&
            players! <= 30 &&
            liars != null &&
            liars! >= 1 &&
            liars! < players!,
    };
  }
}

typedef QuizResult = ({
  QuizRound round,
  String title,
  QuizGroup group,
  int count,
  List<String> correctWords,
  List<String> passedWords,
  Set<int> liarIndices,
  String? word,
  BallotBox? ballots,
});

final quizRoundProvider = NotifierProvider(QuizRoundController.new);

class QuizRoundController extends Notifier<QuizRound?> {
  int _lastId = 0;
  GameEntry _entry = GameEntry.home;
  bool _continued = false;
  bool _playable = false;
  bool _exited = false;
  QuizResult? _result;
  int? _sourceId;
  bool _viewed = false;
  bool _lastQuestionViewed = false;
  final _displayedImages = <int>{};

  int get displayedImageCount => _displayedImages.length;

  @override
  QuizRound? build() {
    // 세션이 바뀌면 직전 결과와 다음 플레이를 연결하지 않는다.
    ref.listen(
      monetizationRecorderProvider,
      (_, _) => _sourceId = null,
    );
    return null;
  }

  bool canPlay(int qid) {
    final round = state;
    final quiz = ref.read(selectedQuizProvider);
    return round != null &&
        round.hasSettings &&
        round.quizId == qid &&
        quiz?.id == qid &&
        quiz?.type == round.type &&
        _continued &&
        !_exited &&
        _result == null;
  }

  QuizResult? resultFor(int? id) {
    final result = _result;
    final quiz = ref.read(selectedQuizProvider);
    if (result == null ||
        result.round.id != id ||
        state?.id != id ||
        !result.round.hasSettings ||
        quiz?.id != result.round.quizId ||
        quiz?.type != result.round.type) {
      return null;
    }
    return result;
  }

  void prepare(GameEntry entry) {
    _entry = entry;
    _result = null;
    _displayedImages.clear();
    state = null;
  }

  void start({
    required void Function() onContinue,
    Duration? duration,
    int? passes,
    int? players,
    int? liars,
    PublicGoodSettings? publicGood,
    bool replay = false,
  }) {
    if (state != null && !_continued && !_exited) return;
    final quiz = ref.read(selectedQuizProvider);
    final type = quiz?.type;
    if (quiz == null || quiz.id <= 0 || type == null) return;

    final round = (
      id: _lastId + 1,
      quizId: quiz.id,
      type: type,
      entry: replay ? GameEntry.replay : _entry,
      level: ref.read(levelProvider),
      duration: duration,
      passes: passes,
      players: publicGood?.players ?? players,
      publicGood: publicGood,
      liars: liars,
    );
    if (!round.hasSettings) return;
    _lastId = round.id;
    _continued = _playable = _exited = false;
    _result = null;
    _lastQuestionViewed = _viewed = false;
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
        _result != null ||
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
    final recorder = ref.read(monetizationRecorderProvider);
    final source = _sourceId;
    _sourceId = null;
    // 직전 결과는 실제로 표시된 첫 새 판에서 한 번만 소비한다.
    recorder.game(
      GameEvent.playable,
      roundId: round.id,
      type: round.type,
      sourceRoundId: source,
    );
    if (source != null && round.entry == GameEntry.replay) {
      // 같은 설정으로 재시작한 경우에만 별도 기록한다.
      recorder.game(
        GameEvent.replayStarted,
        roundId: round.id,
        type: round.type,
        sourceRoundId: source,
      );
    }
  }

  // 마지막 문항의 첫 표시와 사용자의 완료 선택을 분리한다.
  void lastQuestion(int? id, int number) {
    final round = state;
    if (round == null ||
        round.id != id ||
        !_playable ||
        _exited ||
        _result != null ||
        _lastQuestionViewed ||
        number < 1) {
      return;
    }
    _lastQuestionViewed = true;
    // 이미지가 실패한 경우에는 이 이벤트를 보내지 않는다.
    ref
        .read(monetizationRecorderProvider)
        .game(
          GameEvent.lastQuestionViewed,
          roundId: round.id,
          type: round.type,
          questionNumber: number,
        );
  }

  bool complete(
    int? id, {
    int? count,
    PassState? pass,
    Set<int>? liarIndices,
    String? word,
    BallotBox? ballots,
  }) {
    final round = state;
    if (round == null ||
        round.id != id ||
        !_playable ||
        !canPlay(round.quizId)) {
      return false;
    }
    final valid = switch (round.type) {
      QuizType.image => displayedImageCount > 0,
      QuizType.question => _lastQuestionViewed && (count ?? 0) > 0,
      QuizType.pass =>
        pass != null && pass.finished && pass.itemCount > 0,
      QuizType.liar =>
        liarIndices?.length == round.liars && word != null,
      QuizType.publicGood =>
        ballots != null &&
            ballots.full &&
            ballots.settings == round.publicGood,
      QuizType.fly => false,
    };
    if (!valid) return false;
    final quiz = ref.read(selectedQuizProvider)!;
    _result = (
      round: round,
      title: quiz.title,
      group: quiz.group,
      count: switch (round.type) {
        QuizType.image => displayedImageCount,
        // 시간이 먼저 끝난 경우 아직 판정하지 않은 제시어는 제외한다.
        QuizType.pass =>
          pass!.correctWords.length + pass.passedWords.length,
        _ => count ?? 0,
      },
      correctWords: List<String>.unmodifiable(
        pass?.correctWords ?? const [],
      ),
      passedWords: List<String>.unmodifiable(
        pass?.passedWords ?? const [],
      ),
      liarIndices: Set<int>.unmodifiable(liarIndices ?? const {}),
      word: word,
      ballots: round.type == QuizType.publicGood ? ballots : null,
    );
    // 결과가 고정된 판은 이후 종료나 중복 완료를 기록하지 않는다.
    ref
        .read(monetizationRecorderProvider)
        .game(
          GameEvent.completed,
          roundId: round.id,
          type: round.type,
        );
    return true;
  }

  // 결과를 실제 표시한 판만 다음 플레이의 출처가 된다.
  bool resultViewed(int? id) {
    final result = resultFor(id);
    if (result == null || _viewed) return false;
    _viewed = true;
    _sourceId = result.round.id;
    // 결과 진입 전 게임이 끝나는 패스도 표시 시점에만 기록한다.
    ref
        .read(monetizationRecorderProvider)
        .game(
          GameEvent.resultViewed,
          roundId: result.round.id,
          type: result.round.type,
        );
    return true;
  }

  // 명시적 중도 종료만 집계한다.
  void exit(int? roundId) {
    final round = state;
    if (round == null ||
        round.id != roundId ||
        _exited ||
        _result != null) {
      return;
    }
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
