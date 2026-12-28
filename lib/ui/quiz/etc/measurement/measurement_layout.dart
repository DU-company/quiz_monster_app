import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/quiz/etc/measurement/measurement_records.dart';

class MeasurementLayout extends ConsumerWidget {
  const MeasurementLayout({
    super.key,
    required this.title,
    required this.hint,
    this.wideTitle,
    this.wideHint,
    required this.pad,
    required this.button,
    required this.values,
    required this.unit,
    required this.rounds,
  });

  final String title;
  final String hint;
  final String? wideTitle;
  final String? wideHint;
  final Widget pad;
  final Widget button;
  final List<String> values;
  final String unit;
  final int rounds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final gap = theme.layout.pagePadding;
    final compact = MediaQuery.sizeOf(context).height < 700;
    final spacing = compact ? 12.0 : 22.0;
    final scaler = MediaQuery.textScalerOf(context);
    // 신호로 바뀌는 첫 프레임에도 패드 위치를 유지한다.
    Widget line(String text, TextStyle style) => SizedBox(
      height: scaler.scale(style.fontSize!) * style.height!,
      child: FittedBox(
        alignment: Alignment.centerLeft,
        fit: BoxFit.scaleDown,
        child: Text(text, style: style),
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final wide = context.isTabletLandscape && box.maxWidth >= 720;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            line(
              wide ? wideTitle ?? title : title,
              theme.typo.quizTitle.copyWith(
                fontSize: compact ? 23 : 27,
              ),
            ),
            const SizedBox(height: 6),
            line(
              wide ? wideHint ?? hint : hint,
              theme.typo.quizSubtitle.copyWith(fontSize: 15),
            ),
          ],
        );
        final records = MeasurementRecords(
          values,
          unit: unit,
          rounds: rounds,
          highlightIndex: values.length - 1,
          vertical: wide,
        );
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            SizedBox(height: spacing),
            Expanded(child: pad),
            SizedBox(height: spacing),
            records,
            SizedBox(height: compact ? 16 : 40),
          ],
        );
        return wide
            ? SplitLayout.sidebar(
                left: pad,
                right: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 20,
                  children: [heading, records],
                ),
                rightFooter: button,
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      gap,
                      compact ? 4 : 20,
                      gap,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, box) =>
                                SingleChildScrollView(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: box.maxHeight,
                                    ),
                                    child: IntrinsicHeight(
                                      child: body,
                                    ),
                                  ),
                                ),
                          ),
                        ),
                        button,
                      ],
                    ),
                  ),
                ),
              );
      },
    );
  }
}
