import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/common/layout/setting_layout.dart';
import 'package:quiz_monster/ui/quiz_settings/time/quiz_start_button.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/widgets/time_picker.dart';

class SetTimeScreen extends ConsumerWidget {
  static String routeName = 'time';

  const SetTimeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedQuiz = ref.watch(selectedQuizProvider);
    final isPassQuiz = selectedQuiz?.type == QuizType.pass;
    final timeState = ref.watch(timeViewModelProvider);
    final viewModel = ref.read(timeViewModelProvider.notifier);
    return SettingLayout(
      label: isPassQuiz ? '총 게임 시간을\n설정해 주세요' : '1인 제한 시간을\n설정해 주세요',
      body: TimePicker(
        newDuration: timeState,
        onTimerDurationChanged: viewModel.onTimeChanged,
      ),
      footer: QuizStartButton(
        label: 'START',
        onStart: viewModel.onTapStart,
      ),
    );
  }
}
