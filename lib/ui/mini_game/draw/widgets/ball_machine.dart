import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/ball_physics.dart';

class BallMachine extends ConsumerStatefulWidget {
  const BallMachine({
    super.key,
    required this.labels,
    required this.candidates,
    required this.winnerId,
    required this.animation,
    required this.running,
    required this.reduced,
    required this.runId,
  });

  final Map<int, String> labels;
  final List<int> candidates;
  final int? winnerId;
  final Animation<double> animation;
  final bool running;
  final bool reduced;
  final int runId;

  @override
  ConsumerState<BallMachine> createState() => _BallMachineState();
}

class _BallMachineState extends ConsumerState<BallMachine> {
  late BallField _field;
  final _text = <(int, bool), TextPainter>{};

  @override
  void initState() {
    super.initState();
    _configure(reset: true);
  }

  @override
  void didUpdateWidget(BallMachine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = !mapEquals(widget.labels, oldWidget.labels);
    if (changed) _clearLabels();
    if (changed ||
        widget.runId != oldWidget.runId ||
        widget.running != oldWidget.running ||
        widget.winnerId != oldWidget.winnerId ||
        !listEquals(widget.candidates, oldWidget.candidates)) {
      _configure(reset: changed);
    }
  }

  void _configure({required bool reset}) {
    final winner = widget.winnerId;
    // 연속 추첨은 남은 공 위치를 유지하고 명단 변경·재시작 때만 다시 배치한다.
    if (reset || winner == null) {
      _field = BallField(
        widget.candidates,
        capacity: widget.labels.length,
      );
    }
    if (widget.running && winner != null) {
      _field.begin(winner, widget.runId);
    } else {
      _field.settle(winner);
    }
  }

  void _clearLabels() {
    for (final painter in _text.values) {
      painter.dispose();
    }
    _text.clear();
  }

  @override
  void dispose() {
    _clearLabels();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    return ExcludeSemantics(
      child: FittedBox(
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(350, 340),
            painter: _MachinePainter(widget, _field, theme, _text),
          ),
        ),
      ),
    );
  }
}

class _MachinePainter extends CustomPainter {
  _MachinePainter(this.machine, this.field, this.theme, this.text)
    : super(repaint: machine.animation);

  final BallMachine machine;
  final BallField field;
  final AppTheme theme;
  final Map<(int, bool), TextPainter> text;
  static const _center = Offset(175, 128);

  @override
  void paint(Canvas canvas, Size size) {
    if (machine.running && !machine.reduced) {
      field.advance(machine.animation.value);
    }
    final paint = Paint();
    _drawMachine(canvas, paint);
    final visible = [...field.balls]
      ..sort((a, b) => a.depth.compareTo(b.depth));
    for (final ball in visible) {
      _drawBall(
        canvas,
        paint,
        ball.id,
        _center + ball.center,
        field.radius * ball.scale,
        depth: ball.depth,
      );
    }

    final output = field.output;
    if (output != null) {
      final t = field.exitProgress;
      final start = BallField.wall - field.radius;
      final y =
          start + (BallField.trayY - start) * (.35 + .65 * t) * t;
      final r = field.radius + (29 - field.radius) * t;
      _drawBall(
        canvas,
        paint,
        output,
        _center + Offset(0, y),
        r,
        winner: !machine.running,
      );
    }
  }

  void _drawMachine(Canvas canvas, Paint paint) {
    final colors = theme.color;
    canvas.drawPath(
      Path()
        ..moveTo(87, 235)
        ..lineTo(263, 235)
        ..lineTo(279, 310)
        ..quadraticBezierTo(281, 320, 268, 320)
        ..lineTo(82, 320)
        ..quadraticBezierTo(69, 320, 71, 310)
        ..close(),
      paint..color = colors.ink,
    );
    canvas.drawCircle(_center, 127, paint);
    canvas.drawCircle(_center, 124, paint..color = colors.canvas);
    canvas.drawCircle(
      _center,
      121,
      paint..color = colors.hintContainer,
    );
    canvas.drawCircle(
      _center,
      120,
      paint..color = colors.mutedSurface,
    );
    canvas.drawArc(
      Rect.fromCircle(center: _center, radius: 103),
      3.42,
      .96,
      false,
      paint
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 10
        ..color = colors.canvas,
    );

    void bar(Rect bounds, double radius, Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bounds, Radius.circular(radius)),
        paint
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    bar(const Rect.fromLTWH(78, 245, 194, 12), 6, colors.ink);
    bar(const Rect.fromLTWH(136, 260, 78, 55), 19, colors.subtext);
    bar(
      const Rect.fromLTWH(137, 261, 76, 53),
      18,
      Color.lerp(colors.ink, colors.subtext, .55)!,
    );
    for (var i = 0; i < 3; i++) {
      final y = 279.0 + i * 7;
      canvas.drawLine(
        Offset(92.0 - i, y),
        Offset(117, y),
        paint
          ..strokeWidth = 3
          ..color = colors.inactiveContainer,
      );
    }
    const lamp = Offset(245, 286);
    canvas.drawCircle(lamp, 10, paint..color = colors.canvas);
    canvas.drawCircle(lamp, 7, paint..color = colors.primary);
  }

  void _drawBall(
    Canvas canvas,
    Paint paint,
    int id,
    Offset center,
    double r, {
    bool winner = false,
    double depth = 0,
  }) {
    final colors = theme.color;
    final dark = id % 4 == 1;
    final fill = winner
        ? colors.primary
        : dark
        ? colors.ink
        : id % 4 == 3
        ? colors.divider
        : colors.canvas;
    final border = math.min(2.2, r * .16);
    canvas.drawCircle(center, r, paint..color = colors.ink);
    canvas.drawCircle(center, r - border, paint..color = fill);
    // 글자 배치는 ID별로 한 번만 계산하고, 움직일 때는 위치와 크기만 바꾼다.
    final label = text.putIfAbsent((id, winner), () {
      final value = machine.labels[id]!;
      return TextPainter(
        text: TextSpan(
          text: value,
          style: theme.typo.quizTitle.copyWith(
            color: winner || dark ? colors.onPrimary : colors.ink,
            height: 1.1,
            fontSize: 23,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
    final scale = math.min(
      r * .78 / 23,
      r * 1.63 / math.max(1, label.width),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    label.paint(canvas, Offset(-label.width / 2, -label.height / 2));
    canvas.restore();
    if (depth < 0) {
      canvas.drawCircle(
        center,
        r,
        paint
          ..color = colors.mutedSurface.withValues(
            alpha: -depth * .32,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_MachinePainter old) =>
      old.field != field ||
      old.machine != machine ||
      old.theme != theme;
}
