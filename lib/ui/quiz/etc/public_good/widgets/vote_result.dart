import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/public_good.dart';

class VoteResult extends ConsumerWidget {
  const VoteResult({super.key, required this.box});
  final BallotBox box;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final wide = context.isTabletLandscape;
    final summary = box.common == box.personal
        ? '동점 · 개인만 적용'
        : box.passed
        ? '공공 과반수 · 각자 선택한 내용 적용'
        : '공공 과반수 미달 · 개인만 적용';

    Widget breakdown(VoteChoice choice) {
      final common = choice == VoteChoice.common;
      final count = common ? box.common : box.personal;
      final total = common && box.donation > 0
          ? '총 ${box.donation ~/ 1000},000원'
          : null;
      final penalty = count > 0
          ? box.settings.penaltyFor(choice)
          : null;
      final task = count == 0
          ? '선택한 사람 없음'
          : common && !box.passed
          ? '무효 · 할 일 없음'
          : box.settings.action(choice);
      return Column(
        crossAxisAlignment: wide
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${choice.label} 선택자 $count명',
                style: theme.typo.quizTitle,
              ),
              if (!wide && total != null)
                Text(
                  total,
                  style: theme.typo.quizTitle.copyWith(
                    color: colors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            task,
            textAlign: wide ? TextAlign.center : TextAlign.start,
            style: theme.typo.quizSubtitle,
          ),
          if (wide && total != null) ...[
            const SizedBox(height: 4),
            Text(
              total,
              style: theme.typo.quizTitle.copyWith(
                color: colors.primary,
                fontSize: 14,
              ),
            ),
          ],
          if (penalty != null) ...[
            const SizedBox(height: 4),
            Text(
              '페널티 · $penalty',
              textAlign: wide ? TextAlign.center : TextAlign.start,
              style: theme.typo.quizTitle.copyWith(fontSize: 14),
            ),
          ],
        ],
      );
    }

    Widget voters(VoteChoice choice) {
      final numbers = box.voters(choice);
      if (numbers.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(
          alignment: wide
              ? WrapAlignment.center
              : WrapAlignment.start,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final number in numbers)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.mutedSurface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$number번',
                  style: theme.typo.quizTitle.copyWith(fontSize: 15),
                ),
              ),
          ],
        ),
      );
    }

    // 페널티나 긴 문구가 한쪽에만 있어도 번호 묶음은 같은 높이에서 시작한다.
    TableRow resultRow(Widget Function(VoteChoice) cell) => TableRow(
      children: [
        cell(VoteChoice.common),
        const SizedBox.shrink(),
        cell(VoteChoice.personal),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Text(
          box.settings.topic,
          textAlign: TextAlign.center,
          style: theme.typo.quizTitle,
        ),
        const SizedBox(height: 6),
        Text(
          summary,
          textAlign: TextAlign.center,
          style: theme.typo.quizSubtitle,
        ),
        const SizedBox(height: 30),
        if (wide)
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    Breakpoints.mobile - 2 * theme.layout.pagePadding,
              ),
              child: Table(
                columnWidths: const {1: FixedColumnWidth(10)},
                children: [resultRow(breakdown), resultRow(voters)],
              ),
            ),
          )
        else
          for (final choice in VoteChoice.values) ...[
            if (choice == VoteChoice.personal)
              Divider(height: 37, color: colors.divider),
            breakdown(choice),
            voters(choice),
          ],
        const SizedBox(height: 18),
      ],
    );
  }
}
