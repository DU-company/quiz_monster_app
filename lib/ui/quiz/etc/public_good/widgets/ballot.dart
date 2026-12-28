import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/public_good.dart';
import 'package:quiz_monster/ui/quiz/etc/public_good/public_good_view_model.dart';

class VoteHeading extends ConsumerWidget {
  const VoteHeading({
    super.key,
    required this.settings,
    required this.state,
  });
  final PublicGoodSettings settings;
  final VoteState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final voting = state.cast < settings.players;
    final counting = state.revealed.isNotEmpty;
    final number = state.cast + 1;
    final wide = context.isTabletLandscape;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (voting)
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text(
                '$number번 플레이어',
                style: theme.typo.quizTitle.copyWith(
                  fontSize: wide ? 18 : 16,
                ),
              ),
              Text(
                '$number / ${settings.players}명',
                style: theme.typo.quizSubtitle.copyWith(fontSize: 13),
              ),
            ],
          )
        else
          Text(
            settings.topic,
            style: theme.typo.quizSubtitle,
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 10),
        Text(
          voting ? settings.topic : (counting ? '개표 중' : '투표 완료'),
          textAlign: TextAlign.center,
          style: theme.typo.headline3.copyWith(
            fontSize: wide ? 36 : 28,
            color: theme.color.ink,
          ),
        ),
        if (!voting) ...[
          const SizedBox(height: 8),
          Text(
            counting
                ? '공공 ${settings.quorum}표 이상이면 성립'
                : '화면을 모두에게 보여 주세요.',
            textAlign: TextAlign.center,
            style: theme.typo.quizSubtitle,
          ),
        ],
      ],
    );
  }
}

class BallotChoices extends ConsumerWidget {
  const BallotChoices({
    super.key,
    required this.settings,
    required this.selected,
    required this.onSelect,
  });
  final PublicGoodSettings settings;
  final VoteChoice? selected;
  final ValueChanged<VoteChoice> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    Widget option(VoteChoice choice) {
      final checked = selected == choice;
      final ink = checked ? colors.primary : colors.ink;
      return Semantics(
        selected: checked,
        inMutuallyExclusiveGroup: true,
        child: OutlinedButton(
          onPressed: () => onSelect(choice),
          style: OutlinedButton.styleFrom(
            foregroundColor: ink,
            backgroundColor: checked
                ? colors.primary.withValues(alpha: .045)
                : colors.canvas,
            side: BorderSide(
              color: checked ? colors.primary : colors.divider,
              width: checked ? 2 : 1.5,
            ),
            padding: const EdgeInsets.symmetric(
              vertical: 20,
              horizontal: 16,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                theme.layout.buttonRadius,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(
                choice == VoteChoice.common
                    ? Icons.people_outline_rounded
                    : Icons.person_outline_rounded,
                size: 28,
                color: ink,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      choice.title,
                      style: theme.typo.quizTitle.copyWith(
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      settings.action(choice),
                      style: theme.typo.quizSubtitle.copyWith(
                        height: 1.4,
                      ),
                    ),
                    if (settings.penaltyFor(choice)
                        case final penalty?) ...[
                      const SizedBox(height: 4),
                      Text(
                        '페널티 · $penalty',
                        style: theme.typo.quizTitle.copyWith(
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                checked
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: checked ? ink : colors.inactive,
                size: 26,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      spacing: 12,
      children: VoteChoice.values.map(option).toList(),
    );
  }
}

class BallotTally extends ConsumerWidget {
  const BallotTally({
    super.key,
    required this.settings,
    required this.revealed,
  });
  final PublicGoodSettings settings;
  final List<VoteChoice> revealed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final common = revealed
        .where((v) => v == VoteChoice.common)
        .length;
    Widget paper(int index) {
      final choice = index < revealed.length ? revealed[index] : null;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 48,
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: switch (choice) {
            VoteChoice.common => colors.primary,
            VoteChoice.personal => colors.ink,
            null => colors.mutedSurface,
          },
          borderRadius: BorderRadius.circular(10),
        ),
        child: choice == null
            ? Icon(
                Icons.lock_outline_rounded,
                color: colors.inactive,
                size: 20,
              )
            : FittedBox(
                child: Text(
                  choice.label,
                  style: theme.typo.button.copyWith(fontSize: 14),
                ),
              ),
      );
    }

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          runSpacing: 8,
          spacing: 8,
          children: List.generate(settings.players, paper),
        ),
        const SizedBox(height: 24),
        FittedBox(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '공공 $common',
                  style: TextStyle(color: colors.primary),
                ),
                TextSpan(
                  text: '   :   ',
                  style: TextStyle(color: colors.inactive),
                ),
                TextSpan(text: '개인 ${revealed.length - common}'),
              ],
            ),
            style: theme.typo.headline4.copyWith(color: colors.ink),
          ),
        ),
      ],
    );
  }
}
