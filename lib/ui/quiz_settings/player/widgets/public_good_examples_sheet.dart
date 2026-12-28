import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/public_good.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz_settings/widgets/setting_stepper.dart';

const _examples = [
  PublicGoodSettings(topic: '편의점빵'),
  PublicGoodSettings(
    topic: '뒷정리',
    common: '함께 청소하고 설거지하기',
    personal: '청소 및 설거지 면제',
    penalty: '쓰레기 버리고 오기(음쓰 포함)',
  ),
  PublicGoodSettings(
    topic: '야식비',
    common: '야식비 나눠 내기',
    personal: '야식비 면제',
    penalty: '포장해 오거나 배달 받으러 나가기',
  ),
  PublicGoodSettings(
    topic: '아이스크림',
    common: '아이스크림 사러 다녀오기',
    personal: '심부름 면제',
    penalty: '남은 아이스크림 중에서 고르기',
  ),
  PublicGoodSettings(
    topic: '바비큐',
    common: '다 같이 고기 굽기',
    personal: '고기 굽기 면제',
    penalty: '상차림',
  ),
  PublicGoodSettings(
    topic: '노래방',
    common: '인기 K-POP 부르기',
    personal: '노래 면제',
    penalty: '댄스 담당',
  ),
];

class PublicGoodExamplesSheet extends ConsumerStatefulWidget {
  const PublicGoodExamplesSheet({super.key, required this.topic});
  final String topic;

  @override
  ConsumerState<PublicGoodExamplesSheet> createState() =>
      _PublicGoodExamplesSheetState();
}

class _PublicGoodExamplesSheetState
    extends ConsumerState<PublicGoodExamplesSheet> {
  late int _index = _examples
      .indexWhere((item) => item.topic == widget.topic)
      .clamp(0, _examples.length - 1);

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final gap = theme.layout.pagePadding;
    final selected = _examples[_index];
    final columns = MediaQuery.textScalerOf(context).scale(15) > 19
        ? 2
        : 3;
    Widget detail(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.typo.quizSubtitle),
        const SizedBox(height: 4),
        Text(value, style: theme.typo.quizTitle),
      ],
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(gap, 12, gap, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '주제 예시',
                    style: theme.typo.headline6.copyWith(
                      color: colors.ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '닫기',
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: colors.ink),
                ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var i = 0;
                      i < _examples.length;
                      i += columns
                    ) ...[
                      if (i > 0) const SizedBox(height: 8),
                      PresetSelector(
                        value: _index,
                        options: {
                          for (
                            var j = i;
                            j < i + columns && j < _examples.length;
                            j++
                          )
                            j: _examples[j].topic,
                        },
                        onChanged: (index) =>
                            setState(() => _index = index),
                      ),
                    ],
                    SizedBox(height: gap),
                    detail(VoteChoice.common.title, selected.common),
                    SizedBox(height: gap),
                    detail(
                      VoteChoice.personal.title,
                      selected.personal,
                    ),
                    SizedBox(height: gap),
                    detail('개인의 페널티', selected.penalty),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: '이 예시 사용',
              onPressed: () {
                if (ModalRoute.isCurrentOf(context) == true) {
                  Navigator.pop(context, selected);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
