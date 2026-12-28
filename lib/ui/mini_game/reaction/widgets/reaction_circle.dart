import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/measurement/measurement_layout.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_measurement.dart';
import 'package:quiz_monster/ui/mini_game/reaction/view_model/reaction_state.dart';

class ReactionCircle extends StatelessWidget {
  const ReactionCircle({
    super.key,
    required this.state,
    required this.onDown,
    required this.onNext,
    required this.onReplay,
  });

  final ReactionState state;
  final ValueChanged<int> onDown;
  final VoidCallback onNext;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    final values = state.resultList
        .map((value) => value.toString())
        .toList();
    if (state.isComplete) {
      return MeasurementLayout.result(
        title: '평균 반응속도',
        hint: '최고 기록 ${state.bestMs} ms',
        score: '${state.averageMs}',
        values: values,
        unit: 'ms',
        bestIndex: state.resultList.indexOf(state.bestMs!),
        onReplay: onReplay,
      );
    }
    final phase = state.phase;
    final recorded = phase == ReactionPhase.recorded;
    final (title, hint, label, action) = switch (phase) {
      ReactionPhase.falseStart => (
        '너무 빨리 눌렀어요',
        '이번 회차는 기록하지 않았어요.',
        '신호 전 터치',
        '다시 시도',
      ),
      ReactionPhase.invalidTime => (
        '시간을 잴 수 없어요',
        '이번 회차를 다시 측정해 주세요.',
        '측정 오류',
        '다시 시도',
      ),
      ReactionPhase.recorded => (
        '${state.currentStep}회차를 마쳤어요',
        '앞으로 ${ReactionMeasurement.rounds - state.currentStep}번 더 측정해요.',
        '이번 기록',
        '다음 회차',
      ),
      ReactionPhase.waitingForRelease => (
        '손을 떼 주세요',
        '모든 손을 떼면 측정을 시작해요.',
        '잠시만요',
        '입력 대기 중',
      ),
      ReactionPhase.paused => (
        '측정이 중단됐어요',
        '돌아오면 이번 회차를 다시 시작해요.',
        '잠시 멈춤',
        '일시 정지',
      ),
      ReactionPhase.measuring || ReactionPhase.signalRequested => (
        '지금 누르세요!',
        '아래 영역을 바로 눌러 주세요.',
        '지금!',
        '누르세요',
      ),
      _ => (
        '초록색이 되면 누르세요',
        '다섯 번 측정해 평균을 알려드려요.',
        '기다리세요',
        '신호 대기 중',
      ),
    };
    return MeasurementLayout(
      title: title,
      hint: hint,
      wideTitle: recorded ? '${state.currentStep}회차 완료' : null,
      wideHint: recorded
          ? '남은 측정 ${ReactionMeasurement.rounds - state.currentStep}회'
          : state.isGreen
          ? '초록색 영역을 바로 눌러 주세요.'
          : null,
      pad: Listener(
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton) onDown(event.pointer);
        },
        child: _SignalPad(
          state: state,
          label: label,
          compact: MediaQuery.sizeOf(context).height < 700,
        ),
      ),
      button: PrimaryButton(
        label: action,
        onPressed: recorded || state.canRetry ? onNext : null,
      ),
      values: values,
      unit: 'ms',
      rounds: ReactionMeasurement.rounds,
    );
  }
}

class _SignalPad extends ConsumerWidget {
  const _SignalPad({
    required this.state,
    required this.label,
    required this.compact,
  });
  final ReactionState state;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final recorded = state.phase == ReactionPhase.recorded;
    final waiting = state.phase == ReactionPhase.waiting;
    final green = state.isGreen;
    return Semantics(
      liveRegion: true,
      excludeSemantics: true,
      label: recorded ? '이번 기록 ${state.resultList.last}밀리초' : label,
      child: Container(
        key: const Key('reaction-pad'),
        height: compact ? 112 : 180,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: green
              ? Colors.lightGreen
              : waiting
              ? colors.ink
              : colors.mutedSurface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!recorded) ...[
                Transform.rotate(
                  angle: -.1,
                  child: SvgPicture.asset(
                    'assets/img/eyes2.svg',
                    width: compact ? 72 : 96,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                label,
                style: theme.typo.quizTitle.copyWith(
                  fontSize: green ? 40 : 24,
                  color: waiting
                      ? colors.canvas
                      : state.canRetry
                      ? colors.primary
                      : colors.ink,
                ),
              ),
              if (recorded)
                Text(
                  '${state.resultList.last} ms',
                  style: theme.typo.number.copyWith(fontSize: 62),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
