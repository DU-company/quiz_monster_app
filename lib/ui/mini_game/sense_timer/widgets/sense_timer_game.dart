import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/measurement/measurement_layout.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/view_model/sense_timer_state.dart';
import 'package:quiz_monster/ui/mini_game/sense_timer/view_model/sense_timer_view_model.dart';
import 'package:quiz_monster/ui/quiz_settings/time/widgets/time_picker.dart';

class SenseTimerGame extends ConsumerWidget {
  const SenseTimerGame({
    super.key,
    required this.state,
    required this.vm,
  });

  final SenseTimerState state;
  final SenseTimerViewModel vm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.isComplete) {
      return MeasurementLayout.result(
        title: '최고 기록',
        hint:
            '목표 시간 ${state.target.inSeconds}초 · 평균 오차 ${state.averageError}초',
        score: state.labels[state.bestIndex],
        values: state.labels,
        unit: '초',
        bestIndex: state.bestIndex,
        onReplay: vm.resetScreen,
      );
    }
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final compact = MediaQuery.sizeOf(context).height < 700;
    final (hint, action) = switch (state.phase) {
      SenseTimerPhase.ready => ('처음 1초만 시간 표시', '시작'),
      SenseTimerPhase.measuring => ('가운데를 눌러 멈추기', '멈추기'),
      SenseTimerPhase.recorded => (
        '${state.step}회차 완료 · 남은 측정 ${SenseTimerState.rounds - state.step}회',
        '다음 회차',
      ),
      SenseTimerPhase.interrupted => (
        '측정 중단 · ${state.step}회차',
        '다시 시도',
      ),
    };
    final value = state.phase == SenseTimerPhase.recorded
        ? SenseTimerState.seconds(state.records.last)
        : '0.00';
    final color = state.measuring ? colors.canvas : colors.ink;
    final digits = theme.typo.number.copyWith(
      fontSize: compact ? 72 : 88,
      height: 1,
      letterSpacing: -2,
      color: color,
    );
    Widget readout(String text) => Text.rich(
      TextSpan(
        text: text,
        style: digits,
        children: [
          if (text != '?')
            TextSpan(
              text: ' 초',
              style: theme.typo.quizTitle.copyWith(
                color: color,
                fontSize: compact ? 24 : 30,
                letterSpacing: 0,
              ),
            ),
        ],
      ),
    );

    // 두 영역 모두 손이 닿는 시점만 측정한다. 손을 뗄 때의 기본 탭은
    // 흡수하고 접근성 동작은 같은 경로로 한 번만 전달한다.
    void activate() => vm.press(state);
    Widget control(String label, Widget child) => Semantics(
      button: true,
      label: label,
      onTap: activate,
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton) {
            vm.press(
              state,
              pointer: event.pointer,
              timeStamp: event.timeStamp,
            );
          }
        },
        child: child,
      ),
    );

    return MeasurementLayout(
      title: '${state.target.inSeconds}초에 멈추기',
      hint: hint,
      wideHint: state.measuring ? '왼쪽을 눌러 멈추기' : null,
      values: state.labels,
      unit: '초',
      rounds: SenseTimerState.rounds,
      pad: state.phase == SenseTimerPhase.ready
          ? Center(
              child: TimePicker(
                mode: TimeMode.target,
                duration: state.target,
                onChanged: vm.setTarget,
              ),
            )
          : control(
              state.phase == SenseTimerPhase.recorded
                  ? '이번 기록 $value초, $action'
                  : action,
              Container(
                key: const Key('sense-timer-pad'),
                height: compact ? 112 : 180,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: state.measuring
                      ? colors.ink
                      : colors.mutedSurface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: state.measuring
                      ? _FirstSecond(vm: vm, readout: readout)
                      : readout(value),
                ),
              ),
            ),
      button: control(
        action,
        PrimaryButton(label: action, keepColorsWhenDisabled: true),
      ),
    );
  }
}

/// 첫 1초 동안 숫자만 다시 그리고, 이후에는 물음표를 고정한다.
class _FirstSecond extends StatefulWidget {
  const _FirstSecond({required this.vm, required this.readout});

  final SenseTimerViewModel vm;
  final Widget Function(String value) readout;

  @override
  State<_FirstSecond> createState() => _FirstSecondState();
}

class _FirstSecondState extends State<_FirstSecond>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      if (widget.vm.elapsed >= const Duration(seconds: 1)) {
        _ticker.stop();
      }
      setState(() {});
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hundredths = widget.vm.elapsed.inMilliseconds ~/ 10;
    return widget.readout(
      hundredths >= 100 ? '?' : (hundredths / 100).toStringAsFixed(2),
    );
  }
}
