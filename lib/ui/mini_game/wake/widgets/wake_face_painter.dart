import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quiz_monster/core/theme/color/app_color.dart';

/// 시안의 170 × 170 좌표계에서 눈과 숨결만 다시 그린다.
class WakeFacePainter extends CustomPainter {
  WakeFacePainter(this.colors, this.awake, this.motion)
    : super(repaint: motion);

  final AppColor colors;
  final bool awake;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / 170);
    final outline = Paint()
      ..color = colors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3.6;
    if (awake) {
      _angry(canvas, outline, motion.value);
    } else {
      _asleep(canvas, outline, motion.value);
    }
    canvas.restore();
  }

  void _asleep(Canvas canvas, Paint pen, double t) {
    final breath = math.cos(t * 2 * math.pi);
    canvas.save();
    canvas.translate(0, 118 + 1.5 * breath);
    canvas.scale(1, 1 - .025 * breath);
    canvas.translate(0, -118);
    for (final (x, y, w, h) in const [
      (52.0, 96.0, 54.8, 79.0),
      (117.0, 93.0, 64.0, 94.0),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.pi / 18);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        pen,
      );
      canvas.restore();
    }
    canvas.drawPath(
      Path()
        ..moveTo(25, 96)
        ..quadraticBezierTo(42, 118, 78, 105)
        ..moveTo(85, 96)
        ..quadraticBezierTo(110, 124, 147, 103),
      pen..strokeWidth = 4.5,
    );
    canvas.restore();

    final z = Path()
      ..moveTo(-6, -7)
      ..lineTo(6, -7)
      ..lineTo(-6, 7)
      ..lineTo(6, 7);
    pen.strokeWidth = 3.8;
    for (var i = 0; i < 3; i++) {
      final progress = (t + i / 3) % 1;
      final alpha = (math.min(progress, 1 - progress) * 5).clamp(
        0.0,
        1.0,
      );
      canvas.save();
      canvas.translate(75 + 51 * progress, 51 - 39 * progress);
      canvas.rotate(-.1 - .2 * math.cos(progress * 2 * math.pi));
      canvas.scale(.45 + .73 * progress);
      canvas.drawPath(
        z,
        pen..color = colors.ink.withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  void _angry(Canvas canvas, Paint pen, double t) {
    final open = Curves.easeOutBack.transform(
      (t * 2.5).clamp(0.0, 1.0),
    );
    canvas.translate(85, 90);
    canvas.rotate(.115 * math.sin(6 * math.pi * t) * (1 - t));
    canvas.scale(1.04, .15 + .89 * open);
    canvas.translate(-85, -90);
    canvas.drawPath(
      Path()
        ..moveTo(23, 62)
        ..quadraticBezierTo(9, 126, 45, 132)
        ..cubicTo(66, 135, 78, 108, 78, 88)
        ..close()
        ..moveTo(88, 88)
        ..cubicTo(80, 111, 92, 138, 112, 137)
        ..cubicTo(141, 136, 157, 90, 147, 52)
        ..close(),
      pen,
    );
    final pupil = Paint()..color = colors.ink;
    canvas.drawCircle(const Offset(55, 90), 14, pupil);
    canvas.drawCircle(const Offset(116, 91), 17, pupil);
    pen.strokeWidth = 8;
    canvas.drawLine(const Offset(19, 59), const Offset(79, 87), pen);
    canvas.drawLine(const Offset(86, 87), const Offset(152, 47), pen);
    canvas.drawPath(
      Path()
        ..moveTo(29, 26)
        ..relativeQuadraticBezierTo(2, 10, 10, 8)
        ..relativeMoveTo(8, -1)
        ..relativeQuadraticBezierTo(8, -2, 7, -11)
        ..moveTo(32, 50)
        ..relativeQuadraticBezierTo(-2, -8, 8, -9)
        ..relativeMoveTo(8, 0)
        ..relativeQuadraticBezierTo(9, -2, 11, 6),
      pen
        ..strokeWidth = 4.5
        ..color = colors.primary,
    );
  }

  @override
  bool shouldRepaint(WakeFacePainter oldDelegate) =>
      colors != oldDelegate.colors ||
      awake != oldDelegate.awake ||
      motion != oldDelegate.motion;
}
