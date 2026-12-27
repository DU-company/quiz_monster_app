import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/common/layout/setting_layout.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_button.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_screen.dart';

class SetLevelScreen extends ConsumerWidget {
  static const routeName = 'level';
  const SetLevelScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SetTimeScreen(
      firstPage: SettingPage(
        step: SettingStep.level,
        label: '난이도 선택',
        body: LevelButton(
          level: ref.watch(levelProvider),
          onLevelChanged: (level) =>
              ref.read(levelProvider.notifier).state = level,
        ),
      ),
    );
  }
}
