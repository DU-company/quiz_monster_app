import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/quiz/detail/widgets/playable_frame.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_field.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_state.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_view_model.dart';

class FlyScreen extends ConsumerStatefulWidget {
  const FlyScreen({
    super.key,
    required this.showAnswerPressed,
    required this.onNext,
    required this.isLast,
    required this.remainingSeconds,
    required this.active,
    required this.revealed,
  });

  final VoidCallback showAnswerPressed;
  final VoidCallback onNext;
  final bool isLast;
  final int remainingSeconds;
  final bool active;
  final bool revealed;

  @override
  ConsumerState<FlyScreen> createState() => _FlyScreenState();
}

class _FlyScreenState extends ConsumerState<FlyScreen>
    with SingleTickerProviderStateMixin {
  final _question = flyViewModelProvider(Object());
  final _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker(
    (time) => _elapsed.value = time,
  );

  @override
  void dispose() {
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final question = ref.watch(_question);
    final revealed = widget.revealed;
    final expired = widget.remainingSeconds <= 0;
    final moving =
        widget.active &&
        !expired &&
        !revealed &&
        !MediaQuery.disableAnimationsOf(context);
    if (moving && !_ticker.isActive) {
      _elapsed.value = Duration.zero;
      _ticker.start();
    } else if (!moving && _ticker.isActive) {
      _ticker.stop();
    }

    final compact = MediaQuery.sizeOf(context).height < 640;
    final title = revealed
        ? '총 ${question.flyCount}마리'
        : expired
        ? '시간 종료'
        : '파리를 세어 보세요';
    final hint = revealed
        ? '위에서 아래 순서'
        : expired
        ? '정답을 확인해 보세요.'
        : '몇 마리인지 말한 뒤 정답을 확인하세요.';
    final scaler = MediaQuery.textScalerOf(context);
    final titleSize = compact ? 23.0 : 27.0;

    // 공개 전후 글자 폭이 달라져도 놀이 영역의 높이와 원점은 같다.
    Widget line(String text, TextStyle style) => SizedBox(
      height:
          math.min(
            scaler.scale(style.fontSize!),
            style.fontSize! * 1.6,
          ) *
          1.35,
      child: FittedBox(
        alignment: Alignment.centerLeft,
        fit: BoxFit.scaleDown,
        child: Text(text, style: style),
      ),
    );

    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: revealed || expired,
          child: line(
            title,
            theme.typo.quizTitle.copyWith(
              fontSize: titleSize,
              color: revealed || expired
                  ? theme.color.primary
                  : theme.color.ink,
            ),
          ),
        ),
        const SizedBox(height: 6),
        line(hint, theme.typo.quizSubtitle.copyWith(fontSize: 15)),
      ],
    );
    final board = DecoratedBox(
      decoration: BoxDecoration(
        color: theme.color.mutedSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            if (size.isEmpty) {
              return const SizedBox.shrink();
            }
            final field = question.layout(size);
            if (expired) field.stop();
            if (revealed) field.reveal();
            if (widget.active) {
              recordPlayableFrame(context, ref, QuizType.fly);
            }
            return _field(theme, question, field, moving);
          },
        ),
      ),
    );
    final button = PrimaryButton(
      label: !revealed
          ? '정답 확인'
          : widget.isLast
          ? '다시하기'
          : '다음 문제',
      onPressed: !widget.active
          ? null
          : revealed
          ? widget.onNext
          : widget.showAnswerPressed,
    );
    if (context.isTabletLandscape) {
      return Expanded(
        child: SplitLayout.sidebar(
          left: board,
          right: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [heading, const SizedBox(height: 30), button],
          ),
        ),
      );
    }
    return Expanded(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, compact ? 8 : 20, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            SizedBox(height: compact ? 10 : 20),
            Expanded(child: board),
            SizedBox(height: compact ? 12 : 20),
            button,
          ],
        ),
      ),
    );
  }

  Widget _field(
    AppTheme theme,
    FlyState question,
    FlyField field,
    bool moving,
  ) {
    return ExcludeSemantics(
      child: Flow(
        key: const ValueKey('fly-field'),
        delegate: _FlyFlow(question, field, moving ? _elapsed : null),
        children: [
          for (final fly in field.flies)
            SvgPicture.asset(
              'assets/img/fly.svg',
              key: ValueKey('fly-${fly.id}'),
            ),
          for (final fly in field.flies)
            SvgPicture.asset(
              'assets/img/fly_wings.svg',
              key: ValueKey('fly-wings-${fly.id}'),
            ),
          if (field.revealed)
            for (final fly in field.flies)
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.color.ink,
                  border: Border.all(
                    color: theme.color.canvas,
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${fly.number}',
                      style: theme.typo.number.copyWith(
                        fontSize: 13,
                        height: 1,
                        color: theme.color.canvas,
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// Flow는 각 SVG를 별도 레이어에 보관한다. 이동 중에는 변환 행렬만 갱신한다.
class _FlyFlow extends FlowDelegate {
  _FlyFlow(this.question, this.field, this.elapsed)
    : diameter = field.diameter,
      super(repaint: elapsed);

  final FlyState question;
  final FlyField field;
  final ValueNotifier<Duration>? elapsed;
  final double diameter;

  @override
  BoxConstraints getConstraintsForChild(
    int i,
    BoxConstraints constraints,
  ) => BoxConstraints.tight(
    Size.square(
      i < 2 * field.flies.length ? diameter * .74 : field.labelSize,
    ),
  );

  @override
  void paintChildren(FlowPaintingContext context) {
    question.paintFrame(elapsed?.value);
    final count = field.flies.length;
    for (final fly in field.flies) {
      final half = context.getChildSize(fly.id)!.width / 2;
      final pose = Matrix4.identity()
        ..translateByDouble(
          fly.center.dx,
          fly.center.dy - diameter * .12,
          0,
          1,
        )
        ..rotateZ(fly.heading + math.pi / 2);
      final beat = question.wingBeat(fly.id);
      context.paintChild(
        count + fly.id,
        transform: pose.clone()
          ..scaleByDouble(.8 + .2 * beat, 1.08 - .32 * beat, 1, 1)
          ..translateByDouble(-half, -half, 0, 1),
      );
      context.paintChild(
        fly.id,
        transform: pose..translateByDouble(-half, -half, 0, 1),
      );
    }
    // 번호는 모든 파리보다 위에 그려 다른 몸통이나 날개에 가리지 않는다.
    if (!field.revealed) return;
    final radius = field.labelSize / 2;
    for (final fly in field.flies) {
      final center = fly.labelCenter!;
      context.paintChild(
        2 * count + fly.id,
        transform: Matrix4.translationValues(
          center.dx - radius,
          center.dy - radius,
          0,
        ),
      );
    }
  }

  @override
  bool shouldRelayout(_FlyFlow oldDelegate) =>
      diameter != oldDelegate.diameter;

  @override
  bool shouldRepaint(_FlyFlow oldDelegate) =>
      field != oldDelegate.field || elapsed != oldDelegate.elapsed;
}
