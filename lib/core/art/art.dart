import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/programme.dart';
import '../theme/app_theme.dart';

/// Every picture in this app is drawn here, in code, from the app's own
/// subject: the bowl of the pelvic floor, the lift of a contraction, the
/// weeks as they rise. No stock art, no empty boxes.

/// The hero: a bowl, and the lift coming out of it. The three arcs are the
/// three sessions of the day; the dot is the cue.
class LiftArt extends StatelessWidget {
  const LiftArt({super.key, this.height = 168, this.dim = false});

  final double height;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LiftPainter(
          bowl: p.sea,
          arcs: [p.seaSoft, p.sandSoft, p.sand],
          cue: dim ? p.inkSoft : p.sand,
          ground: p.cardDeep,
        ),
      ),
    );
  }
}

class _LiftPainter extends CustomPainter {
  _LiftPainter({
    required this.bowl,
    required this.arcs,
    required this.cue,
    required this.ground,
  });

  final Color bowl;
  final List<Color> arcs;
  final Color cue;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h * 0.50;

    // Three nested rings: the levels the programme climbs, and the hold at
    // the centre. A ring is the shape of a contraction held still.
    final outer = h * 0.40;
    final middle = h * 0.27;
    final inner = h * 0.13;

    canvas.drawCircle(
      Offset(cx, cy),
      outer,
      Paint()
        ..color = arcs.first.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.045,
    );
    canvas.drawCircle(
      Offset(cx, cy),
      middle,
      Paint()
        ..color = arcs[1].withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.05,
    );
    canvas.drawCircle(Offset(cx, cy), inner, Paint()..color = bowl);

  }

  @override
  bool shouldRepaint(covariant _LiftPainter old) =>
      old.bowl != bowl || old.cue != cue || old.ground != ground;
}

/// The twelve weeks as rising bars, with the current week marked. Real
/// numbers from the programme, not decoration.
class WeeksArt extends StatelessWidget {
  const WeeksArt({super.key, required this.currentWeek, this.height = 84});

  final int currentWeek;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WeeksPainter(
          current: currentWeek,
          done: p.sage,
          current_: p.sea,
          rest: p.cardDeep,
        ),
      ),
    );
  }
}

class _WeeksPainter extends CustomPainter {
  _WeeksPainter({
    required this.current,
    required this.done,
    required this.current_,
    required this.rest,
  });

  final int current;
  final Color done;
  final Color current_;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    final n = basePlan.length;
    final gap = size.width * 0.012;
    final barW = (size.width - gap * (n - 1)) / n;
    final maxHold = basePlan.map((w) => w.holdSeconds).reduce(math.max);
    for (var i = 0; i < n; i++) {
      final week = basePlan[i];
      final frac = week.holdSeconds / maxHold;
      final h = size.height * (0.25 + 0.75 * frac);
      final x = i * (barW + gap);
      final color = i + 1 < current
          ? done
          : i + 1 == current
              ? current_
              : rest;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - h, barW, h),
        Radius.circular(barW * 0.35),
      );
      canvas.drawRRect(r, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _WeeksPainter old) => old.current != current;
}

/// The symptom log as a sparkline of the real entries, oldest to newest.
class TrendArt extends StatelessWidget {
  const TrendArt({super.key, required this.values, this.height = 72});

  /// One number per logged day, oldest first. Leaks per day.
  final List<int> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _TrendPainter(
          values: values,
          line: p.sea,
          fill: p.seaSoft,
          empty: p.cardDeep,
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.line,
    required this.fill,
    required this.empty,
  });

  final List<int> values;
  final Color line;
  final Color fill;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height * 0.45, size.width, 3),
        const Radius.circular(2),
      );
      canvas.drawRRect(r, Paint()..color = empty);
      return;
    }
    final maxV = (values.reduce(math.max) + 1).clamp(2, 99).toDouble();
    final inset = size.width * 0.012;
    final usable = size.width - inset * 2;
    final dx = usable / (values.length - 1);
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = inset + dx * i;
      final y = size.height - (values[i] / maxV) * (size.height * 0.80) - 6;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final area = Path.from(path)
      ..lineTo(size.width - inset, size.height)
      ..lineTo(inset, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = fill.withValues(alpha: 0.55));
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) => old.values != values;
}

/// A quiet mark for the sources screen: an open book, two pages, drawn flat.
class BookArt extends StatelessWidget {
  const BookArt({super.key, this.height = 96});

  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _BookPainter(page: p.card, line: p.sea, ink: p.inkSoft),
      ),
    );
  }
}

class _BookPainter extends CustomPainter {
  _BookPainter({required this.page, required this.line, required this.ink});

  final Color page;
  final Color line;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final left = Path()
      ..moveTo(cx, h * 0.22)
      ..quadraticBezierTo(cx - w * 0.16, h * 0.10, cx - w * 0.30, h * 0.20)
      ..lineTo(cx - w * 0.30, h * 0.82)
      ..quadraticBezierTo(cx - w * 0.16, h * 0.72, cx, h * 0.84)
      ..close();
    final right = Path()
      ..moveTo(cx, h * 0.22)
      ..quadraticBezierTo(cx + w * 0.16, h * 0.10, cx + w * 0.30, h * 0.20)
      ..lineTo(cx + w * 0.30, h * 0.82)
      ..quadraticBezierTo(cx + w * 0.16, h * 0.72, cx, h * 0.84)
      ..close();
    canvas.drawPath(left, Paint()..color = page);
    canvas.drawPath(right, Paint()..color = page);
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawPath(left, stroke);
    canvas.drawPath(right, stroke);
    canvas.drawLine(Offset(cx, h * 0.24), Offset(cx, h * 0.84), stroke);
    for (var i = 0; i < 3; i++) {
      final y = h * (0.38 + i * 0.12);
      canvas.drawLine(Offset(w * 0.28, y), Offset(cx - w * 0.06, y),
          Paint()..color = ink.withValues(alpha: 0.5)..strokeWidth = 2);
      canvas.drawLine(Offset(cx + w * 0.06, y), Offset(w * 0.72, y),
          Paint()..color = ink.withValues(alpha: 0.5)..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(covariant _BookPainter old) => old.line != line;
}
