import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_text.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/quiz_detail_success_view.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/level/set_level_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/pass/set_pass_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/time_count_screen.dart';

class StartQuizDialog extends ConsumerStatefulWidget {
  final QuizModel model;
  final GameEntry entry;

  const StartQuizDialog({
    super.key,
    required this.model,
    this.entry = GameEntry.home,
  });

  static Future<void> show(
    BuildContext context,
    QuizModel model,
    GameEntry entry,
  ) => showDialog<void>(
    context: context,
    builder: (_) => StartQuizDialog(model: model, entry: entry),
  );

  @override
  ConsumerState<StartQuizDialog> createState() =>
      _StartQuizDialogState();
}

class _StartQuizDialogState extends ConsumerState<StartQuizDialog> {
  bool _confirmed = false;
  QuizModel get model => widget.model;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final supported = model.type != null && model.id > 0;
    final direct = model.type == QuizType.reaction;
    final compact = MediaQuery.sizeOf(context).height < 650;
    final inset = compact ? 16.0 : 20.0;
    return Dialog(
      backgroundColor: colors.canvas,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.all(inset),
      constraints: BoxConstraints(
        maxWidth: context.isTabletLandscape ? 470 : 404,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: compact ? 16 : 24,
                  bottom: 12,
                ),
                child: QuizTopicIcon(
                  iconUrl: model.iconUrl,
                  size: compact ? 48 : 60,
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: IconButton(
                  tooltip: '닫기',
                  color: colors.ink,
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.close_rounded, size: 22),
                ),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      keepQuizWordsTogether(model.title),
                      semanticsLabel: model.title,
                      textAlign: TextAlign.center,
                      style: theme.typo.headline5.copyWith(
                        fontSize: compact ? 20 : 22,
                        color: colors.ink,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                  if (supported)
                    _QuizDescription(model)
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        '앱 업데이트 후 이용할 수 있는 퀴즈입니다.',
                        textAlign: TextAlign.center,
                        style: theme.typo.quizSubtitle,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(inset),
            child: PrimaryButton(
              label: !supported
                  ? '확인'
                  : direct
                  ? '시작하기'
                  : '게임 설정하기',
              onPressed: supported
                  ? () => onTapStart(context, ref)
                  : () => context.pop(),
            ),
          ),
        ],
      ),
    );
  }

  void onTapStart(BuildContext context, WidgetRef ref) {
    if (_confirmed || model.type == null || model.id <= 0) return;
    _confirmed = true;
    final rounds = ref.read(quizRoundProvider.notifier);
    rounds.prepare(widget.entry);
    ref.read(selectedQuizProvider.notifier).state = model;
    ref.read(levelProvider.notifier).state = null;
    ref.read(currentIndexProvider.notifier).state = 0;

    if (model.type == QuizType.reaction) {
      rounds.start(
        onContinue: () {
          if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
            return;
          }
          context.pop();
          context.pushNamed(TimeCountScreen.routeName);
        },
      );
      return;
    }
    if (model.type == QuizType.liar) {
      ref.read(liarCountProvider.notifier).prepareStart();
      context.pop();
      context.pushNamed(PlayerScreen.routeName);
      return;
    }
    ref.invalidate(timeViewModelProvider);
    if (model.type == QuizType.senseTimer) {
      context.pop();
      context.pushNamed(SetTimeScreen.routeName);
      return;
    }
    final pass = model.type == QuizType.pass;
    if (pass) ref.read(passViewModelProvider.notifier).reset();
    context.pop();
    context.pushNamed(
      pass ? SetPassScreen.routeName : SetLevelScreen.routeName,
    );
  }
}

class _QuizDescription extends ConsumerWidget {
  const _QuizDescription(this.quiz);
  final QuizModel quiz;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final mode = switch (quiz.playMode) {
      QuizPlayMode.individual => '개인전',
      QuizPlayMode.team => '팀전',
      QuizPlayMode.group => '단체전',
      null => null,
    };
    final badges = [
      if (mode != null) mode,
      if (quiz.minPlayers case final minimum?) '$minimum인 이상',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (badges.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final label in badges)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.mutedSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    label,
                    style: theme.typo.quizTitle.copyWith(
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (quiz.desc.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            keepQuizWordsTogether(quiz.desc),
            semanticsLabel: quiz.desc,
            textAlign: TextAlign.center,
            style: theme.typo.quizSubtitle.copyWith(
              fontSize: 15,
              height: 1.5,
            ),
          ),
        ],
        if (quiz.example case final example?) ...[
          const SizedBox(height: 14),
          Semantics(
            label: '예시, ${example.question}, 정답 ${example.answer}',
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    example.question,
                    textAlign: TextAlign.center,
                    style: theme.typo.quizTitle.copyWith(
                      fontSize: 16,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: SvgPicture.asset(
                    'assets/icons/example-arrow.svg',
                    width: 18,
                    height: 18,
                    colorFilter: ColorFilter.mode(
                      colors.subtext,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    example.answer,
                    textAlign: TextAlign.center,
                    style: theme.typo.quizTitle.copyWith(
                      fontSize: 16,
                      color: colors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (quiz.instructions.isNotEmpty) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.mutedSurface,
              borderRadius: BorderRadius.circular(
                theme.layout.buttonRadius,
              ),
            ),
            child: Column(
              children: [
                for (final (i, text)
                    in quiz.instructions.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: MediaQuery.textScalerOf(
                          context,
                        ).scale(20),
                        height: MediaQuery.textScalerOf(
                          context,
                        ).scale(20),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.ink,
                        ),
                        child: Text(
                          '${i + 1}',
                          style: theme.typo.number.copyWith(
                            fontSize: 12,
                            color: colors.canvas,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          keepQuizWordsTogether(text),
                          semanticsLabel: text,
                          style: theme.typo.quizSubtitle.copyWith(
                            fontSize: 14,
                            height: 1.5,
                            color: colors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
