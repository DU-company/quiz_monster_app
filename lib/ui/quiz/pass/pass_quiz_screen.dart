import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_detail_model.dart';
import 'package:quiz_monster/ui/common/layout/quiz_detail_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_text.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/pass/pass_result_screen.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';

class PassQuizScreen extends ConsumerStatefulWidget {
  static int playableCount(int available) => available.clamp(0, 30);

  final List<QuizDetailModel> items;
  final PageController pageController;
  final int remainingSeconds;
  final bool Function()? hasTimeLeft;

  const PassQuizScreen({
    super.key,
    required this.items,
    required this.pageController,
    required this.remainingSeconds,
    this.hasTimeLeft,
  });

  @override
  ConsumerState<PassQuizScreen> createState() =>
      _PassQuizScreenState();
}

class _PassQuizScreenState extends ConsumerState<PassQuizScreen> {
  late final int? _roundId;
  bool _openingResult = false;

  int get itemCount =>
      PassQuizScreen.playableCount(widget.items.length);

  @override
  void initState() {
    super.initState();
    _roundId = ref.read(quizRoundProvider)?.id;
    _syncItemCount();
  }

  @override
  void didUpdateWidget(covariant PassQuizScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _syncItemCount();
    }
  }

  void _syncItemCount() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(quizRoundProvider)?.id == _roundId) {
        ref
            .read(passViewModelProvider.notifier)
            .setItemCount(itemCount);
      }
    });
  }

  void _openResult() {
    if (_openingResult ||
        ModalRoute.isCurrentOf(context) != true ||
        ref.read(quizRoundProvider)?.id != _roundId) {
      return;
    }
    _openingResult = true;
    context.goNamed(ResultScreen.routeName, extra: _roundId);
  }

  bool get _canPlay =>
      ModalRoute.isCurrentOf(context) == true &&
      ref.read(quizRoundProvider)?.id == _roundId &&
      widget.remainingSeconds > 0 &&
      // 초 단위 타이머 갱신이 지연돼도 마감 이후 입력은 받지 않는다.
      (widget.hasTimeLeft?.call() ?? true);

  void _answer({required bool passed}) {
    final index = ref.read(currentIndexProvider);
    if (!_canPlay || index < 0 || index >= itemCount) return;
    final viewModel = ref.read(passViewModelProvider.notifier);
    final word = widget.items[index].answer;
    if (passed) {
      viewModel.onTapPass(widget.pageController, word);
    } else {
      viewModel.onTapCorrect(widget.pageController, word);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(passViewModelProvider);
    final currentIndex = ref.watch(currentIndexProvider);
    final isGameOver =
        state.finished ||
        widget.remainingSeconds <= 0 ||
        currentIndex < 0 ||
        currentIndex >= itemCount;

    return QuizDetailLayout(
      limitFooter: isGameOver,
      body: isGameOver && !state.exhausted
          ? const _Prompt('게임 종료')
          : PageView.builder(
              controller: widget.pageController,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: itemCount + 1,
              itemBuilder: (context, index) => index == itemCount
                  ? const _Prompt('게임 종료')
                  : _Prompt(widget.items[index].answer),
            ),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: isGameOver
            ? PrimaryButton(label: '결과 보기', onPressed: _openResult)
            : _PassFooter(
                passCount: state.passCount,
                advancing: state.advancing,
                onAdd: state.didDrink
                    ? null
                    : () {
                        if (_canPlay) {
                          ref
                              .read(passViewModelProvider.notifier)
                              .addPassByDrinking();
                        }
                      },
                onCorrect: () => _answer(passed: false),
                onPass: () => _answer(passed: true),
              ),
      ),
    );
  }
}

class _Prompt extends ConsumerWidget {
  const _Prompt(this.text);

  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final compact = text.characters.length > 6;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(theme.layout.pagePadding),
        child: Text(
          compact ? keepQuizWordsTogether(text) : text,
          semanticsLabel: text,
          textAlign: TextAlign.center,
          style: theme.typo.quizTitle.copyWith(
            fontSize: compact || text.contains(' ')
                ? context.isTabletLandscape
                      ? 56.0
                      : context.layout(48.0, mobile: 32.0)
                : context.isTabletLandscape
                ? 92.0
                : context.layout(64.0, mobile: 50.0),
            fontWeight: FontWeight.w800,
            letterSpacing: -1.5,
          ),
        ),
      ),
    );
  }
}

class _PassFooter extends ConsumerWidget {
  const _PassFooter({
    required this.passCount,
    required this.advancing,
    required this.onAdd,
    required this.onPass,
    required this.onCorrect,
  });

  final int passCount;
  final bool advancing;
  final VoidCallback? onAdd;
  final VoidCallback onPass;
  final VoidCallback onCorrect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final fontSize = MediaQuery.textScalerOf(
      context,
    ).scale(theme.typo.button.fontSize!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onAdd != null)
          Center(
            child: TextButton(
              onPressed: advancing ? null : onAdd,
              style: TextButton.styleFrom(
                foregroundColor: theme.color.subtext,
                textStyle: theme.typo.quizSubtitle,
              ),
              child: const Text(
                '한 잔 마시고 패스 추가 🍺',
                semanticsLabel: '한 잔 마시고 패스 추가',
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: context.isTabletLandscape ? 3 : 2,
              child: PrimaryButton(
                foregroundColor: theme.color.ink,
                backgroundColor: theme.color.mutedSurface,
                label: '패스 $passCount',
                onPressed: passCount <= 0 || advancing
                    ? null
                    : onPass,
              ),
            ),
            if (context.isTabletLandscape)
              const Spacer(flex: 6)
            else
              const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: PrimaryButton(
                label: '맞혔어요',
                onPressed: advancing ? null : onCorrect,
                child: LayoutBuilder(
                  builder: (_, box) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (box.maxWidth >= 4 * fontSize + 28) ...[
                        const Icon(Icons.check_rounded, size: 20),
                        const SizedBox(width: 6),
                      ],
                      const Flexible(
                        child: Text(
                          '맞혔어요',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
