import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/widgets/setting_stepper.dart';

class TimePicker extends ConsumerWidget {
  const TimePicker({
    super.key,
    required this.duration,
    required this.total,
    required this.onChanged,
  });

  final Duration duration;
  final bool total;
  final ValueChanged<Duration> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    String digits(int value) => value.toString().padLeft(2, '0');
    void select(int value) => onChanged(Duration(seconds: value));

    return Column(
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height < 680 ? 8 : 70,
        ),
        SettingStepper(
          label: total ? '게임 시간' : '제한 시간',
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
          maximum: 3599,
          step: total ? 10 : 1,
          onChanged: select,
        ),
        const SizedBox(height: 32),
        PresetSelector(
          options: total
              ? const {120: '2분', 180: '3분', 300: '5분'}
              : const {5: '5초', 10: '10초', 15: '15초'},
          value: duration.inSeconds,
          onChanged: select,
        ),
      ],
    );
  }
}
