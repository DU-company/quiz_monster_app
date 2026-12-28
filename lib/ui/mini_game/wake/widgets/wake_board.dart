import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/color/app_color.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/wake/view_model/wake_view_model.dart';
import 'package:quiz_monster/ui/mini_game/wake/widgets/wake_face_painter.dart';

class WakeBoard extends ConsumerWidget {
  const WakeBoard({
    super.key,
    required this.state,
    required this.motion,
    required this.onPress,
  });
  final WakeState state;
  final Animation<double> motion;
  final ValueChanged<int> onPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(themeServiceProvider).color;
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.biggest.shortestSide;
        final diameter = side * .18;
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size.square(side * .52),
                    painter: WakeFacePainter(
                      colors,
                      state.awake,
                      motion,
                    ),
                  ),
                ),
                for (var i = 0; i < WakeState.count; i++)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center:
                          Offset(side / 2, side / 2) +
                          Offset.fromDirection(
                            i * 2 * math.pi / WakeState.count -
                                math.pi / 2,
                            side * .408,
                          ),
                      width: diameter,
                      height: diameter,
                    ),
                    child: _WakeButton(
                      colors: colors,
                      index: i,
                      size: diameter,
                      state: state,
                      onPress: onPress,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WakeButton extends StatelessWidget {
  const _WakeButton({
    required this.colors,
    required this.index,
    required this.size,
    required this.state,
    required this.onPress,
  });

  final AppColor colors;
  final int index;
  final double size;
  final WakeState state;
  final ValueChanged<int> onPress;

  @override
  Widget build(BuildContext context) {
    final hit = index == state.trigger;
    final down = state.pressed.contains(index);
    final enabled = !down && !state.awake;
    final lift = enabled ? size * .085 : 0.0;
    final color = enabled || hit
        ? colors.primary
        : down
        ? colors.divider
        : colors.hint;
    final label = hit
        ? ', 퀴몬 기상'
        : down
        ? ', 누름'
        : '';
    return Semantics(
      button: true,
      enabled: enabled,
      label: '${index + 1}번 버튼$label',
      child: ClipOval(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => onPress(index) : null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hit ? colors.canvas : colors.mutedSurface,
              border: hit
                  ? Border.all(color: colors.ink, width: size * .04)
                  : null,
            ),
            child: Center(
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 85),
                transform: Matrix4.translationValues(
                  0,
                  -lift * .68,
                  0,
                ),
                width: size * .84,
                height: size * .84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(
                        color,
                        down && !hit ? colors.ink : colors.canvas,
                        down && !hit ? .1 : .08,
                      )!,
                      color,
                    ],
                    stops: [0, down && !hit ? .28 : .75],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color.lerp(color, colors.ink, .34)!,
                      offset: Offset(0, lift),
                    ),
                  ],
                ),
                child: down && !hit
                    ? null
                    : ExcludeSemantics(
                        child: Icon(
                          hit
                              ? Icons.priority_high_rounded
                              : Icons.question_mark_rounded,
                          size: size * .46,
                          color: colors.onPrimary,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
