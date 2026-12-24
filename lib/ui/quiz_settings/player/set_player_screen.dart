import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/layout/setting_layout.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/player/widgets/count_selector.dart';
import 'package:quiz_monster/ui/quiz_settings/time/quiz_start_button.dart';

class PlayerScreen extends ConsumerWidget {
  static const routeName = 'player';
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final players = ref.watch(playerViewModelProvider);
    final liars = ref.watch(liarCountProvider);
    final model = ref.read(liarCountProvider.notifier);
    final colors = ref.watch(themeServiceProvider).color;
    final quiz = ref.watch(selectedQuizProvider);

    return SettingLayout(
      finalPage: SettingPage(
        step: SettingStep.players,
        label: '인원 설정',
        body: Column(
          children: [
            QuizTopicIcon(
              iconUrl: quiz?.iconUrl,
              size: MediaQuery.sizeOf(context).height < 680
                  ? 72
                  : 120,
            ),
            const SizedBox(height: 32),
            CountSelector(
              label: '참여 인원',
              hint: '3~30명',
              count: players,
              minimum: PlayerViewModel.minimumPlayers,
              maximum: PlayerViewModel.maximumPlayers,
              onChanged: model.setPlayers,
            ),
            Divider(height: 1, color: colors.divider),
            CountSelector(
              label: '라이어',
              hint: '참여 인원보다 적게',
              count: liars,
              minimum: 1,
              maximum: players - 1,
              onChanged: model.setCount,
            ),
          ],
        ),
      ),
      footer: QuizStartButton(
        label: '역할 나누기',
        onStart: model.onStart,
      ),
    );
  }
}
