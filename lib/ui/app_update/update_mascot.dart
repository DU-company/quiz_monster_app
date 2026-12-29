import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/color/app_color.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';

/// 카드 윗변을 양손으로 잡고 안내 문구를 내려다보는 퀴몬.
class UpdateMascot extends ConsumerWidget {
  const UpdateMascot({super.key, required this.mandatory});
  final bool mandatory;

  static const width = 328.0;
  static const cardTop = 96.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(themeServiceProvider).color;
    return CustomPaint(
      size: const Size(width, 116),
      painter: _MascotPainter(colors, mandatory),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter(this.colors, this.mandatory);

  final AppColor colors;
  final bool mandatory;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = size.width / UpdateMascot.width;
    canvas.translate(0, UpdateMascot.cardTop * (1 - scale));
    canvas.scale(scale);

    final pen = Paint()
      ..color = colors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.9;
    final fill = Paint()..color = colors.canvas;
    final pupil = Paint()..color = colors.secondary;

    void eye(
      double x,
      double y,
      double w,
      double h,
      double tilt,
      double r,
    ) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(tilt);
      final oval = Rect.fromCenter(
        center: Offset.zero,
        width: w,
        height: h,
      );
      canvas.drawOval(oval, fill);
      canvas.save();
      canvas.clipPath(Path()..addOval(oval), doAntiAlias: true);
      final down = mandatory ? .35 : .17;
      canvas.drawCircle(Offset(0, h * down), r, pupil);
      canvas.restore();
      canvas.drawOval(oval, pen);
      canvas.restore();
    }

    canvas.save();
    canvas.clipRect(
      const Rect.fromLTWH(
        0,
        0,
        UpdateMascot.width,
        UpdateMascot.cardTop,
      ),
    );
    if (mandatory) {
      eye(139, 65, 46, 67, -.19, 14.5);
      eye(192, 57, 55, 81, .085, 14.5);
    } else {
      eye(131, 60, 48, 71, .29, 12);
      eye(189, 66, 59, 86, .29, 15);
    }
    canvas.restore();

    final rays = Paint()
      ..color = colors.tertiary
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    canvas.save();
    if (mandatory) {
      canvas.translate(340, -4);
      canvas.scale(-1, 1);
    }
    canvas.drawLine(const Offset(82, 43), const Offset(94, 49), rays);
    canvas.drawLine(
      const Offset(94, 24),
      const Offset(104, 36),
      rays,
    );
    canvas.drawLine(
      const Offset(113, 16),
      const Offset(116, 26),
      rays,
    );
    canvas.restore();

    pen.strokeWidth = 2.5;
    final hand = Path()
      ..moveTo(-20, 1)
      ..cubicTo(-21, -16, 18, -18, 20, 0)
      ..cubicTo(21, 14, 11, 16, 7, 8)
      ..cubicTo(6, 19, -7, 19, -7, 8)
      ..cubicTo(-11, 16, -21, 13, -20, 1)
      ..close();
    for (final (x, angle) in const [(62.0, .06), (266.0, -.09)]) {
      canvas.save();
      canvas.translate(x, UpdateMascot.cardTop + 1);
      canvas.rotate(angle);
      canvas.drawPath(hand, fill);
      canvas.drawPath(hand, pen);
      canvas.drawLine(const Offset(-7, 8), const Offset(-7, 3), pen);
      canvas.drawLine(const Offset(7, 8), const Offset(7, 3), pen);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MascotPainter old) =>
      colors != old.colors || mandatory != old.mandatory;
}
