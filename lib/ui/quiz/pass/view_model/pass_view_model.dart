import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_state.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_screen.dart';

final passViewModelProvider = NotifierProvider(() => PassViewModel());

class PassViewModel extends Notifier<PassState> {
  final _resolvedIndices = <int>{};
  int _generation = 0;

  @override
  PassState build() {
    state = PassState();
    return state;
  }

  void onPassChanged(int number) {
    state = state.copyWith(passCount: number);
  }

  void setItemCount(int itemCount) {
    if (state.finished || state.itemCount == itemCount) return;
    state = state.copyWith(itemCount: itemCount);
  }

  /// 패스를 사용하지 않겠다
  void onTapNoPass(BuildContext context) {
    state = state.copyWith(passCount: 0);
    onTapNext(context);
  }

  /// Setting 화면에서 다음 버튼을 눌렀을 때
  void onTapNext(BuildContext context) {
    resetForRound(state.passCount);
    context.pushNamed(SetTimeScreen.routeName);
  }

  Future<void> onTapPass(
    PageController pageController,
    String word,
  ) => _answer(pageController, word, passed: true);

  Future<void> onTapCorrect(
    PageController pageController,
    String word,
  ) => _answer(pageController, word, passed: false);

  Future<void> _answer(
    PageController controller,
    String word, {
    required bool passed,
  }) async {
    final index = ref.read(currentIndexProvider);
    if (state.finished ||
        state.advancing ||
        index < 0 ||
        index >= state.itemCount ||
        _resolvedIndices.contains(index) ||
        passed && state.passCount <= 0 ||
        !controller.hasClients ||
        !controller.position.hasViewportDimension) {
      return;
    }
    final page = controller.page;
    if (page == null || (page - index).abs() > 0.001) return;

    // 문항 번호로 한 번만 집계하며 NEXT/PASS가 같은 문항을 중복 처리하지 못하게 한다.
    final generation = _generation;
    _resolvedIndices.add(index);
    final last = _resolvedIndices.length == state.itemCount;
    state = state.copyWith(
      advancing: !last,
      passCount: passed ? state.passCount - 1 : state.passCount,
      passedWords: passed
          ? List.unmodifiable([...state.passedWords, word])
          : null,
      correctWords: passed
          ? null
          : List.unmodifiable([...state.correctWords, word]),
    );
    if (last) {
      // 마지막 입력에서 즉시 확정하고 빈 종료 페이지로 이동한다.
      ref.read(currentIndexProvider.notifier).state = index + 1;
      controller.jumpToPage(index + 1);
      return;
    }
    try {
      await controller.animateToPage(
        index + 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.linear,
      );
      if (ref.mounted &&
          generation == _generation &&
          controller.hasClients) {
        ref.read(currentIndexProvider.notifier).state = index + 1;
      }
    } finally {
      if (ref.mounted && generation == _generation) {
        state = state.copyWith(advancing: false);
      }
    }
  }

  /// 한 잔 마시고 패스 추가
  void addPassByDrinking() {
    if (state.finished || state.didDrink) return;
    state = state.copyWith(
      passCount: state.passCount + 1,
      didDrink: true,
    );
  }

  void finish() {
    if (state.finished) return;
    _generation++;
    state = state.copyWith(timedOut: true, advancing: false);
  }

  void resetForRound(int passes) {
    _generation++;
    _resolvedIndices.clear();
    state = PassState(passCount: passes);
    ref.read(currentIndexProvider.notifier).state = 0;
  }

  void reset() => resetForRound(PassState().passCount);
}
