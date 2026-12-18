import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/programme.dart';
import '../motion/motion.dart';
import '../theme/app_theme.dart';

/// Every picture in this app is drawn here, in code, from the app's own
/// subject: the bowl of the pelvic floor, the lift of a contraction, the
/// weeks as they rise. No stock art, no empty boxes.

/// The hero: a bowl, and the lift coming out of it. The three arcs are the
/// three sessions of the day; the dot is the cue.
class LiftArt extends StatefulWidget {
  const LiftArt({
    super.key,
    this.height = 168,
    this.dim = false,
    this.breathe = false,
  });

  final double height;
  final bool dim;

  /// When true the rings breathe: in for one slow count, out for another. It
  /// is the same movement the session asks for, shown before you start.
  final bool breathe;

  @override
  State<LiftArt> createState() => _LiftArtState();
}

class _LiftArtState extends State<LiftArt>
    with SingleTickerProviderStateMixin {
  AnimationController? _breath;

  @override
  void initState() {
    super.initState();
    if (widget.breathe) {
      _breath = AnimationController(vsync: this, duration: Motion.breath)
        ..repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = _breath;
    if (c == null) return;
    if (Motion.reduced(context)) {
      if (c.isAnimating) c.stop();
      c.value = 0;
    } else if (!c.isAnimating) {
      c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget paint(double breath) => CustomPaint(
          painter: _LiftPainter(
            bowl: p.sea,
            arcs: [p.seaSoft, p.sandSoft, p.sand],
            cue: widget.dim ? p.inkSoft : p.sand,
            ground: p.cardDeep,
            breath: breath,
          ),
        );
    final c = _breath;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: c == null
          ? paint(0)
          : AnimatedBuilder(
              animation: c,
              builder: (_, _) => paint(c.value),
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
    this.breath = 0,
  });

  final Color bowl;
  final List<Color> arcs;
  final Color cue;
  final Color ground;
  final double breath;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h * 0.50;

    // Three nested rings: the levels the programme climbs, and the hold at
    // the centre. A ring is the shape of a contraction held still.
    // The breath: the rings open a little and the hold at the centre opens a
    // little more, the way the muscle does.
    final lift = 1 + 0.09 * breath;
    final outer = h * 0.40 * lift;
    final middle = h * 0.27 * lift;
    final inner = h * 0.13 * (1 + 0.18 * breath);

    canvas.drawCircle(
      Offset(cx, cy),
      outer,
      Paint()
        ..color = arcs.first.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.045 * (1 + 0.25 * breath),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      middle,
      Paint()
        ..color = arcs[1].withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.05 * (1 + 0.18 * breath),
    );
    canvas.drawCircle(Offset(cx, cy), inner, Paint()..color = bowl);

  }

  @override
  bool shouldRepaint(covariant _LiftPainter old) =>
      old.bowl != bowl ||
      old.cue != cue ||
      old.ground != ground ||
      old.breath != breath;
}

/// The twelve weeks as rising bars, with the current week marked. Real
/// numbers from the programme, not decoration.
class WeeksArt extends StatefulWidget {
  const WeeksArt({super.key, required this.currentWeek, this.height = 84});

  final int currentWeek;
  final double height;

  @override
  State<WeeksArt> createState() => _WeeksArtState();
}

class _WeeksArtState extends State<WeeksArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal =
      AnimationController(vsync: this, duration: Motion.reveal);

  @override
  void initState() {
    super.initState();
    _reveal.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) _reveal.value = 1;
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _reveal,
        builder: (_, _) => CustomPaint(
          painter: _WeeksPainter(
            current: widget.currentWeek,
            done: p.sage,
            current_: p.sea,
            rest: p.cardDeep,
            reveal: Curves.easeOutCubic.transform(_reveal.value),
          ),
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
    this.reveal = 1,
  });

  final int current;
  final Color done;
  final Color current_;
  final Color rest;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    final n = basePlan.length;
    final gap = size.width * 0.012;
    final barW = (size.width - gap * (n - 1)) / n;
    final maxHold = basePlan.map((w) => w.holdSeconds).reduce(math.max);
    for (var i = 0; i < n; i++) {
      final week = basePlan[i];
      final frac = week.holdSeconds / maxHold;
      // Each bar rises a beat after the one before it.
      final t = ((reveal * 1.6) - i * 0.06).clamp(0.0, 1.0);
      final h = size.height * (0.25 + 0.75 * frac) * t;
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
  bool shouldRepaint(covariant _WeeksPainter old) =>
      old.current != current || old.reveal != reveal;
}

/// The symptom log as a sparkline of the real entries, oldest to newest.
class TrendArt extends StatefulWidget {
  const TrendArt({super.key, required this.values, this.height = 72});

  /// One number per logged day, oldest first. Leaks per day.
  final List<int> values;
  final double height;

  @override
  State<TrendArt> createState() => _TrendArtState();
}

class _TrendArtState extends State<TrendArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw =
      AnimationController(vsync: this, duration: Motion.reveal);

  @override
  void initState() {
    super.initState();
    _draw.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) _draw.value = 1;
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _draw,
        builder: (_, _) => CustomPaint(
          painter: _TrendPainter(
            values: widget.values,
            line: p.sea,
            fill: p.seaSoft,
            empty: p.cardDeep,
            reveal: Curves.easeOutCubic.transform(_draw.value),
          ),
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
    this.reveal = 1,
  });

  final List<int> values;
  final Color line;
  final Color fill;
  final Color empty;
  final double reveal;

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
    // The line is drawn left to right as the page arrives.
    final shown = (values.length - 1) * reveal.clamp(0.0, 1.0);
    final whole = shown.floor();
    final path = Path();
    for (var i = 0; i <= whole; i++) {
      final x = inset + dx * i;
      final y = size.height - (values[i] / maxV) * (size.height * 0.80) - 6;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    if (whole < values.length - 1) {
      final f = shown - whole;
      final x0 = inset + dx * whole;
      final y0 = size.height - (values[whole] / maxV) * (size.height * 0.80) - 6;
      final x1 = inset + dx * (whole + 1);
      final y1 =
          size.height - (values[whole + 1] / maxV) * (size.height * 0.80) - 6;
      path.lineTo(x0 + (x1 - x0) * f, y0 + (y1 - y0) * f);
    }
    final endX = inset + dx * shown;
    final area = Path.from(path)
      ..lineTo(endX, size.height)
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
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.values != values || old.reveal != reveal;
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
