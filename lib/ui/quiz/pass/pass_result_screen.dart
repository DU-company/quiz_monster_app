import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/dialog/base_confirm_dialog.dart';
import 'package:quiz_monster/ui/common/widgets/error_message_widget.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';
import 'package:quiz_monster/ui/quiz/result/result_actions.dart';

class ResultScreen extends ConsumerStatefulWidget {
  static String routeName = 'result';
  const ResultScreen({super.key, this.roundId});
  final int? roundId;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  // 재시작 광고 중 화면이 다시 그려져도 직전 결과를 유지한다.
  late final QuizResult? _snapshot = ref
      .read(quizRoundProvider.notifier)
      .resultFor(widget.roundId);

  @override
  Widget build(BuildContext context) {
    final result = _snapshot;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (ModalRoute.of(context)?.isCurrent ?? false)) {
          _showHomeDialog();
        }
      },
      child: DefaultLayout(
        child:
            result == null || result.round.type == QuizType.reaction
            ? ErrorMessageWidget(
                message: '퀴즈 결과를 확인할 수 없습니다.\n목록에서 다시 선택해 주세요.',
                label: '홈으로',
                onTap: () => context.goNamed(QuizScreen.routeName),
              )
            : AnchoredBannerLayout(
                placement: AdPlacement.resultBanner,
                roundId: result.round.id,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: result.round.type == QuizType.pass
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _Top(
                                      correctCount:
                                          result.correctWords.length,
                                      itemCount: result.count,
                                    ),
                                    const Divider(),
                                    _Body(
                                      passedWords: result.passedWords,
                                      correctWords:
                                          result.correctWords,
                                    ),
                                  ],
                                )
                              : _Summary(result),
                        ),
                      ),
                    ),
                    ResultActions(roundId: result.round.id),
                  ],
                ),
              ),
      ),
    );
  }

  void _showHomeDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => BaseConfirmDialog(
        title: '홈으로',
        content: '퀴즈 결과를 닫고 홈으로 이동할까요?',
        confirmLabel: '홈으로',
        cancelLabel: '취소',
        onTapConfirm: () {
          if (ModalRoute.isCurrentOf(dialogContext) != true) return;
          Navigator.of(dialogContext).pop();
          leaveResult(context, ref);
        },
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary(this.result);
  final QuizResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final liars = result.liarIndices.toList()..sort();
    final summary = liars.isEmpty
        ? '${result.count}문제를 풀었어요'
        : '라이어는 ${liars.map((i) => "${i + 1}번").join(", ")}';
    return Column(
      children: [
        SvgPicture.asset('assets/img/wow.svg', height: 72),
        const SizedBox(height: 24),
        Text(
          result.title,
          textAlign: TextAlign.center,
          style: theme.typo.subtitle1,
        ),
        const SizedBox(height: 8),
        Text(
          summary,
          textAlign: TextAlign.center,
          style: theme.typo.headline3,
        ),
        if (result.word != null) ...[
          const SizedBox(height: 12),
          Text(
            '제시어  ${result.word}',
            textAlign: TextAlign.center,
            style: theme.typo.subtitle1,
          ),
        ],
      ],
    );
  }
}

class _Top extends ConsumerWidget {
  final int correctCount;
  final int itemCount;

  const _Top({required this.correctCount, required this.itemCount});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);
    final TextStyle ts = theme.typo.headline3.copyWith(
      fontSize: 28,
      fontFamily: 'Roboto',
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SvgPicture.asset(
          'assets/img/wow.svg',
          height: 72,
          fit: BoxFit.cover,
        ),
        const SizedBox(height: 16),
        SvgPicture.asset(
          'assets/img/eyes1.svg',
          height: 72,
          fit: BoxFit.cover,
        ),

        const SizedBox(height: 16),
        Text(
          '맞힌 문제',
          textAlign: TextAlign.center,
          style: ts.copyWith(fontWeight: FontWeight.w300),
        ),
        const SizedBox(height: 16),
        Text(
          '$correctCount/$itemCount',
          textAlign: TextAlign.center,
          style: ts.copyWith(fontSize: 48),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  final List<String> passedWords;
  final List<String> correctWords;
  const _Body({
    required this.passedWords,
    required this.correctWords,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _WordBox(words: passedWords, label: '패스'),
        Divider(),
        _WordBox(words: correctWords, label: '정답'),
      ],
    );
  }
}

class _WordBox extends ConsumerWidget {
  final String label;
  final List<String> words;
  const _WordBox({required this.words, required this.label});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeServiceProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.typo.headline1.copyWith(
              fontSize: context.layout(48, mobile: 32),
              fontFamily: 'Roboto',
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: List.generate(
            words.length,
            (index) => Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                '[${words[index]}]',
                textAlign: TextAlign.center,
                style: theme.typo.subtitle2.copyWith(
                  fontSize: context.layout(24, mobile: 18),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
