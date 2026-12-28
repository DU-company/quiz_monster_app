import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/common/layout/setting_layout.dart';
import 'package:quiz_monster/ui/quiz_settings/time/quiz_start_button.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/widgets/time_picker.dart';

class SetTimeScreen extends ConsumerWidget {
  static const routeName = 'time';

  const SetTimeScreen({super.key, this.firstPage});

  // 기존 /time 진입은 시간 설정만 표시한다.
  final SettingPage? firstPage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedQuiz = ref.watch(selectedQuizProvider);
    final mode = switch (selectedQuiz?.type) {
      QuizType.pass => TimeMode.total,
      QuizType.senseTimer => TimeMode.target,
      _ => TimeMode.perQuestion,
    };
    final timeState = ref.watch(timeViewModelProvider);
    final viewModel = ref.read(timeViewModelProvider.notifier);
    return SettingLayout(
      firstPage: firstPage,
      finalPage: SettingPage(
        step: SettingStep.time,
        label: mode.title,
        body: TimePicker(
          mode: mode,
          duration: timeState,
          onChanged: viewModel.onTimeChanged,
        ),
      ),
      footer: QuizStartButton(
        label: '시작하기',
        onStart: viewModel.onTapStart,
      ),
    );
  }
}
