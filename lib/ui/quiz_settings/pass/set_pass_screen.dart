import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/layout/setting_layout.dart';
import 'package:quiz_monster/ui/quiz/pass/view_model/pass_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/set_time_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/widgets/setting_stepper.dart';

class SetPassScreen extends ConsumerWidget {
  static const routeName = 'pass';
  const SetPassScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      passViewModelProvider.select((s) => s.passCount),
    );
    final viewModel = ref.read(passViewModelProvider.notifier);
    final theme = ref.watch(themeServiceProvider);

    return SetTimeScreen(
      firstPage: SettingPage(
        step: SettingStep.pass,
        label: '패스 횟수',
        body: Column(
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height < 680
                  ? 8
                  : 70,
            ),
            SettingStepper(
              label: '패스 횟수',
              display: Text.rich(
                TextSpan(
                  text: '$count',
                  style: theme.typo.number.copyWith(fontSize: 68),
                  children: [
                    TextSpan(
                      text: ' 회',
                      style: theme.typo.headline5.copyWith(
                        color: theme.color.ink,
                      ),
                    ),
                  ],
                ),
              ),
              value: count,
              minimum: 0,
              maximum: 9,
              onChanged: viewModel.onPassChanged,
            ),
            const SizedBox(height: 32),
            PresetSelector(
              options: const {0: '0회', 3: '3회', 5: '5회'},
              value: count,
              onChanged: viewModel.onPassChanged,
            ),
          ],
        ),
      ),
    );
  }
}
