import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/common/layout/setting_layout.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';
import 'package:quiz_monster/ui/quiz/etc/liar/liar_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/player/public_good_settings_screen.dart';
import 'package:quiz_monster/ui/quiz_settings/player/set_player_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/player/widgets/count_selector.dart';
import 'package:quiz_monster/ui/quiz_settings/time/quiz_start_button.dart';

class PlayerScreen extends ConsumerWidget {
  static const routeName = 'player';
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quiz = ref.watch(selectedQuizProvider);
    if (quiz?.type == QuizType.publicGood) {
      return PublicGoodSettingsScreen(iconUrl: quiz?.iconUrl);
    }
    final players = ref.watch(playerViewModelProvider);
    final liars = ref.watch(liarCountProvider);
    final model = ref.read(liarCountProvider.notifier);
    final colors = ref.watch(themeServiceProvider).color;

    final icon = QuizTopicIcon(
      iconUrl: quiz?.iconUrl,
      size: MediaQuery.sizeOf(context).height < 680 ? 72 : 120,
    );
    final counts = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
    );
    return SettingLayout(
      finalPage: SettingPage(
        step: SettingStep.players,
        label: '인원 설정',
        body: context.isTabletLandscape
            ? Row(
                children: [
                  Expanded(child: Center(child: icon)),
                  Expanded(child: counts),
                ],
              )
            : Column(
                children: [icon, const SizedBox(height: 32), counts],
              ),
      ),
      footer: QuizStartButton(label: '게임 시작', onStart: model.onStart),
    );
  }
}
