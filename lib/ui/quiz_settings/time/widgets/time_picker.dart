import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/widgets/setting_stepper.dart';

enum TimeMode {
  perQuestion('한 문제당 시간', '제한 시간', {5: '5초', 10: '10초', 15: '15초'}),
  total('전체 시간', '게임 시간', {
    120: '2분',
    180: '3분',
    300: '5분',
  }, step: 10),
  target('목표 시간', '목표 시간', {
    3: '3초',
    5: '5초',
    10: '10초',
  }, maximum: 30);

  const TimeMode(
    this.title,
    this.label,
    this.options, {
    this.step = 1,
    this.maximum = 3599,
  });

  final String title;
  final String label;
  final Map<int, String> options;
  final int step;
  final int maximum;
}

class TimePicker extends ConsumerWidget {
  const TimePicker({
    super.key,
    required this.duration,
    required this.mode,
    required this.onChanged,
  });

  final Duration duration;
  final TimeMode mode;
  final ValueChanged<Duration> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    String digits(int value) => value.toString().padLeft(2, '0');
    void select(int value) => onChanged(Duration(seconds: value));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mode != TimeMode.target)
          SizedBox(
            height: MediaQuery.sizeOf(context).height < 680 ? 8 : 70,
          ),
        SettingStepper(
          label: mode.label,
          semanticValue:
              '${minutes == 0 ? "" : "$minutes분 "}$seconds초',
          display: Text(
            '${digits(minutes)}:${digits(seconds)}',
            style: theme.typo.number.copyWith(
              fontSize: 68,
              letterSpacing: -2,
            ),
          ),
          value: duration.inSeconds,
          minimum: 3,
          maximum: mode.maximum,
          step: mode.step,
          onChanged: select,
        ),
        SizedBox(height: mode == TimeMode.target ? 16 : 32),
        PresetSelector(
          options: mode.options,
          value: duration.inSeconds,
          onChanged: select,
        ),
      ],
    );
  }
}
