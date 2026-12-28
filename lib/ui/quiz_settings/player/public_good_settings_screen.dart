import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/public_good.dart';
import 'package:quiz_monster/ui/common/layout/setting_layout.dart';
import 'package:quiz_monster/ui/common/widgets/quiz_topic_icon.dart';
import 'package:quiz_monster/ui/quiz_settings/player/widgets/count_selector.dart';
import 'package:quiz_monster/ui/quiz_settings/player/widgets/public_good_examples_sheet.dart';
import 'package:quiz_monster/ui/quiz_settings/time/quiz_start_button.dart';

class PublicGoodSettingsScreen extends ConsumerStatefulWidget {
  const PublicGoodSettingsScreen({super.key, required this.iconUrl});
  final String? iconUrl;

  @override
  ConsumerState<PublicGoodSettingsScreen> createState() =>
      _PublicGoodSettingsScreenState();
}

class _PublicGoodSettingsScreenState
    extends ConsumerState<PublicGoodSettingsScreen> {
  late final _initial =
      ref.read(quizRoundProvider)?.publicGood ??
      const PublicGoodSettings();
  late int _players = _initial.players;
  late bool _disclose = _initial.disclose;
  late final _topic = TextEditingController(text: _initial.topic);
  late final _common = TextEditingController(text: _initial.common);
  late final _personal = TextEditingController(
    text: _initial.personal,
  );
  late final _penalty = TextEditingController(text: _initial.penalty);
  bool _submitted = false;
  bool _starting = false;

  @override
  void dispose() {
    _topic.dispose();
    _common.dispose();
    _personal.dispose();
    _penalty.dispose();
    super.dispose();
  }

  void _start(VoidCallback onContinue) {
    if (_starting) return;
    FocusScope.of(context).unfocus();
    final settings = PublicGoodSettings(
      players: _players,
      disclose: _disclose,
      topic: _topic.text.trim(),
      common: _common.text.trim(),
      personal: _personal.text.trim(),
      penalty: _penalty.text.trim(),
    );
    if (!settings.isValid) {
      setState(() => _submitted = true);
      return;
    }
    _starting = true;
    ref
        .read(quizRoundProvider.notifier)
        .start(publicGood: settings, onContinue: onContinue);
  }

  Future<void> _showExamples() async {
    if (_starting || ModalRoute.isCurrentOf(context) != true) return;
    FocusScope.of(context).unfocus();
    final example = await showModalBottomSheet<PublicGoodSettings>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: ref.read(themeServiceProvider).color.canvas,
      builder: (_) =>
          PublicGoodExamplesSheet(topic: _topic.text.trim()),
    );
    if (!mounted || example == null || _starting) return;
    setState(() {
      _topic.text = example.topic;
      _common.text = example.common;
      _personal.text = example.personal;
      _penalty.text = example.penalty;
      _submitted = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final compact = MediaQuery.sizeOf(context).height < 680;
    Widget field(
      String label,
      TextEditingController controller, {
      String? condition,
      bool optional = false,
    }) {
      final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          theme.layout.buttonRadius,
        ),
        borderSide: BorderSide.none,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(label, style: theme.typo.quizTitle),
              if (controller == _topic)
                TextButton(
                  onPressed: _showExamples,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.primary,
                    textStyle: theme.typo.quizTitle.copyWith(
                      fontSize: 14,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('예시 보기'),
                ),
              if (condition != null)
                Text(
                  condition,
                  style: theme.typo.quizSubtitle.copyWith(
                    fontSize: 13,
                  ),
                ),
            ],
          ),
          if (controller != _topic) const SizedBox(height: 8),
          TextField(
            controller: controller,
            maxLength: controller == _topic ? 32 : 48,
            style: theme.typo.subtitle2.copyWith(color: colors.ink),
            cursorColor: colors.primary,
            textInputAction: controller == _penalty
                ? TextInputAction.done
                : TextInputAction.next,
            onChanged: (_) {
              if (_submitted) setState(() {});
            },
            decoration: InputDecoration(
              hintText: '$label 입력',
              errorText:
                  _submitted &&
                      !optional &&
                      controller.text.trim().isEmpty
                  ? '내용을 입력해 주세요.'
                  : null,
              filled: true,
              fillColor: colors.mutedSurface,
              counterText: '',
              border: border,
              focusedBorder: border.copyWith(
                borderSide: BorderSide(color: colors.primary),
              ),
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
        ],
      );
    }

    return SettingLayout(
      firstPage: SettingPage(
        step: SettingStep.players,
        label: '인원 설정',
        body: Column(
          children: [
            QuizTopicIcon(
              iconUrl: widget.iconUrl,
              size: compact ? 72 : 120,
            ),
            SizedBox(height: compact ? 12 : 32),
            CountSelector(
              label: '참여 인원',
              hint: '3~20명',
              count: _players,
              minimum: PublicGoodSettings.minPlayers,
              maximum: PublicGoodSettings.maxPlayers,
              onChanged: (value) => setState(() => _players = value),
            ),
            Divider(height: 1, color: colors.divider),
            SwitchListTile.adaptive(
              contentPadding: const EdgeInsets.symmetric(
                vertical: 10,
              ),
              title: Text('투표자 공개', style: theme.typo.quizTitle),
              subtitle: Text(
                _disclose ? '결과에서 선택별 번호 공개' : '결과에서 득표수만 공개',
                style: theme.typo.quizSubtitle,
              ),
              activeTrackColor: colors.primary,
              value: _disclose,
              onChanged: (value) => setState(() => _disclose = value),
            ),
          ],
        ),
      ),
      finalPage: SettingPage(
        step: SettingStep.topic,
        label: '주제 설정',
        body: Column(
          spacing: compact ? 12 : 18,
          children: [
            field('주제', _topic),
            field(
              VoteChoice.common.title,
              _common,
              condition:
                  '과반수 필요 (${PublicGoodSettings.quorumFor(_players)}표 이상)',
            ),
            field(
              VoteChoice.personal.title,
              _personal,
              condition: '투표 결과와 무관',
            ),
            field(
              '개인의 페널티',
              _penalty,
              condition: '결과와 무관하게 개인 선택자만 적용',
              optional: true,
            ),
          ],
        ),
      ),
      footer: QuizStartButton(label: '게임 시작', onStart: _start),
    );
  }
}
