import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_detail_entity.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_params.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_state.dart';
import 'package:quiz_monster/ui/quiz/detail/view_model/quiz_detail_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

import '../../data/quiz_statistics_test.dart' show quiz;

class _Rounds extends QuizRoundController {
  void begin(
    int id, {
    int? level,
    QuizType type = QuizType.question,
  }) {
    state = (
      id: id,
      quizId: 1,
      type: type,
      entry: GameEntry.home,
      level: level,
      duration: const Duration(seconds: 10),
      passes: null,
      players: null,
      liars: null,
      publicGood: null,
    );
  }
}

class _Source extends Fake implements QuizDataSource {
  final levels = <int?>[];
  final responses = <Completer<List<QuizDetailEntity>>>[];

  @override
  Future<List<QuizDetailEntity>> fetchQuizDetails(
    PaginationParams params,
  ) {
    levels.add(params.p_level);
    final response = Completer<List<QuizDetailEntity>>();
    responses.add(response);
    return response.future;
  }

  void succeed(int index) {
    responses[index].complete([
      QuizDetailEntity(
        id: 'item-$index',
        level: 1,
        imgUrl: null,
        question: '질문',
        answer: '정답',
      ),
    ]);
  }
}

void main() {
  final details = quizDetailViewModelProvider(1);
  late ProviderContainer container;
  late _Rounds rounds;
  late _Source source;
  setUp(() {
    source = _Source();
    rounds = _Rounds();
    container = ProviderContainer(
      overrides: [
        quizDataSourceProvider.overrideWithValue(source),
        quizRoundProvider.overrideWith(() => rounds),
      ],
    );
    container.read(quizRoundProvider.notifier);
    container.read(selectedQuizProvider.notifier).state = quiz(1);
    container.read(levelProvider.notifier).state = 3;
  });
  tearDown(() => container.dispose());

  Future<void> flush() => Future<void>.delayed(Duration.zero);
  String item() =>
      (container.read(details) as QuizDetailSuccess).items.single.id;

  test('판의 난이도 무관 설정과 사전 조회를 상세 화면까지 공유한다', () async {
    rounds.begin(1);
    final countdown = container.listen(details, (_, _) {});
    await flush();
    container.listen(details, (_, _) {});
    countdown.close();
    source.succeed(0);
    await flush();
    expect(source.levels, [null]);
    expect(item(), 'item-0');

    rounds.begin(2, level: 2);
    expect(container.read(details), isA<QuizDetailLoading>());
    await flush();
    expect(source.levels, [null, 2]);
    source.succeed(1);
    await flush();
    expect(item(), 'item-1');
  });

  test('같은 퀴즈의 이전 판 응답과 재시도 전 오류는 현재 응답을 덮지 않는다', () async {
    rounds.begin(1);
    container.listen(details, (_, _) {});
    await flush();
    rounds.begin(2, level: 1);
    expect(container.read(details), isA<QuizDetailLoading>());
    await flush();
    final retry = container.read(details.notifier).getQuizDetails();
    expect(source.levels, [null, 1, 1]);
    source.succeed(2);
    await retry;
    source.succeed(0);
    source.responses[1].completeError(StateError('late'));
    await flush();
    expect(item(), 'item-2');
  });

  test('판 없이 상세에 직접 진입하면 현재 선택한 난이도를 사용한다', () async {
    container.listen(details, (_, _) {});
    await flush();
    expect(source.levels, [3]);
    source.succeed(0);
    await flush();
    expect(item(), 'item-0');
  });

  test('파리 세기 재시작은 기존 상세 화면을 로딩 상태로 되돌리지 않는다', () async {
    container.read(selectedQuizProvider.notifier).state = quiz(
      1,
      QuizType.fly,
    );
    rounds.begin(1, type: QuizType.fly);
    container.listen(details, (_, _) {});
    await flush();
    final initial = container.read(details);
    expect(initial, isA<QuizDetailSuccess>());
    rounds.begin(2, type: QuizType.fly);
    expect(container.read(details), same(initial));
    expect(source.levels, isEmpty);
  });
}
