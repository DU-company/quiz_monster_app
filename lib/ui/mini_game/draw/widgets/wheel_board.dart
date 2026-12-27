import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_motion.dart';

const _circle = 2 * math.pi;

final wheelMotionRandomProvider = Provider<math.Random>(
  (ref) => math.Random(),
);

class WheelBoard extends ConsumerWidget {
  const WheelBoard({
    super.key,
    required this.labels,
    required this.layout,
    required this.spin,
    required this.animation,
    required this.running,
    required this.reduced,
  });

  final Map<int, String> labels;
  final WheelSpin? spin;
  final WheelLayout layout;
  final Animation<double> animation;
  final bool running;
  final bool reduced;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    return ExcludeSemantics(
      child: FittedBox(
        child: SizedBox(
          width: 350,
          height: 340,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: animation,
                builder: (context, child) {
                  final t = !running
                      ? 1.0
                      : reduced
                      ? 0.0
                      : animation.value;
                  return Transform.rotate(
                    angle: spin?.angleAt(t) ?? 0,
                    child: child,
                  );
                },
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: const Size.square(312),
                    painter: _Disc(theme, labels, layout),
                  ),
                ),
              ),
              Container(
                width: 66,
                height: 66,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.canvas,
                  border: Border.all(color: colors.ink, width: 3),
                ),
                child: SvgPicture.asset('assets/img/eyes2.svg'),
              ),
              Positioned(
                top: 4,
                child: AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) => Transform.rotate(
                    angle: running && !reduced
                        ? spin?.pointerAt(animation.value) ?? 0
                        : 0,
                    alignment: Alignment.topCenter,
                    child: child,
                  ),
                  child: CustomPaint(
                    size: const Size(32, 48),
                    painter: _Pointer(colors.primary, colors.canvas),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Disc extends CustomPainter {
  _Disc(this.theme, this.labels, this.layout);
  final WheelLayout layout;
  final AppTheme theme;
  final Map<int, String> labels;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = theme.color;
    final outline = Paint()
      ..color = colors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final fill = Paint();

    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawCircle(Offset.zero, 154.5, outline..strokeWidth = 3);
    if (labels.isEmpty) return;
    for (var i = 0; i < 72; i++) {
      canvas.drawLine(
        const Offset(0, -153),
        Offset(0, i % 3 == 0 ? -148 : -150),
        outline..strokeWidth = i % 3 == 0 ? 1.8 : 1,
      );
      canvas.rotate(_circle / 72);
    }
    const bounds = Rect.fromLTWH(-146, -146, 292, 292);
    for (final entry in labels.entries) {
      final cell = layout.sectors[entry.key];
      final slice = cell.sweep;
      canvas.save();
      canvas.rotate(cell.center);
      final sector = Path();
      if (labels.length == 1) {
        sector.addOval(bounds);
      } else {
        sector
          ..moveTo(0, 0)
          ..arcTo(bounds, -math.pi / 2 - slice / 2, slice, false)
          ..close();
      }
      fill.color = entry.key.isEven
          ? colors.canvas
          : colors.mutedSurface;
      canvas.drawPath(sector, fill);
      canvas.drawPath(
        sector,
        outline..strokeWidth = math.min(1.5, slice * 16),
      );

      final label = TextPainter(
        text: TextSpan(
          text: entry.value,
          style: theme.typo.quizTitle.copyWith(
            fontSize: labels.length == 1 ? 30 : 21,
            height: 1.1,
            color: colors.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      // 좁은 칸은 반지름 방향으로 읽어 여섯 글자도 이웃 칸과 겹치지 않게 한다.
      final radial = slice < .68;
      final width = radial
          ? 82.0
          : 160 * math.sin(math.min(slice, math.pi) / 2);
      var scale = math.min(1.0, width / math.max(1, label.width));
      if (radial) {
        // 글자 상자의 안쪽 두 모서리가 경계선에서 최소 2만큼 떨어지게 한다.
        final slope = math.tan(slice / 2);
        final available = 188 * slope * .9;
        scale = math.min(
          scale,
          available / (label.height + label.width * slope),
        );
      }
      canvas.save();
      canvas.translate(0, radial ? -94 : -95);
      if (radial) canvas.rotate(-math.pi / 2);
      canvas.scale(scale);
      label.paint(
        canvas,
        Offset(-label.width / 2, -label.height / 2),
      );
      label.dispose();
      canvas.restore();
      canvas.restore();
    }
    for (final angle in layout.pegs) {
      final peg = Offset(
        141 * math.sin(angle),
        -141 * math.cos(angle),
      );
      canvas.drawCircle(peg, 4, fill..color = colors.ink);
      canvas.drawCircle(peg, 2, fill..color = colors.canvas);
    }
  }

  @override
  bool shouldRepaint(_Disc old) =>
      theme != old.theme ||
      labels != old.labels ||
      layout != old.layout;
}

class _Pointer extends CustomPainter {
  _Pointer(this.color, this.edge);
  final Color edge;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(1, 7)
      ..quadraticBezierTo(-1, 0, 7, 0)
      ..lineTo(25, 0)
      ..quadraticBezierTo(33, 0, 31, 7)
      ..lineTo(19, 43)
      ..quadraticBezierTo(16, 51, 13, 43)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Pointer old) =>
      old.color != color || old.edge != edge;
}
