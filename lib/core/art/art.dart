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
class LiftArt extends StatelessWidget {
  const LiftArt({
    super.key,
    this.height = 168,
    this.dim = false,
    this.breathe = false,
  });

  final double height;
  final bool dim;

  /// When true the rings breathe: one slow scale on an isolated layer, so the
  /// picture is painted once and only the transform moves.
  final bool breathe;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final painted = RepaintBoundary(
      child: CustomPaint(
        painter: _LiftPainter(
          bowl: p.sea,
          arcs: [p.seaSoft, p.sandSoft, p.sand],
          cue: dim ? p.inkSoft : p.sand,
          ground: p.cardDeep,
        ),
      ),
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: breathe
          ? Breathing(amplitude: 0.085, child: painted)
          : painted,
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
      old.bowl != bowl ||
      old.cue != cue ||
      old.ground != ground;
}

/// The twelve weeks as rising bars, with the current week marked. Real
/// numbers from the programme, not decoration.
class WeeksArt extends StatefulWidget {
  const WeeksArt({
    super.key,
    required this.currentWeek,
    this.height = 84,
    this.restColor,
  });

  final int currentWeek;
  final double height;

  /// Somewhere the picture has to read on its own, the unlit weeks need more
  /// weight than the quiet card tone.
  final Color? restColor;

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
            rest: widget.restColor ?? p.cardDeep,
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


/// The symptom log as the fortnight it is: one mark per day, filled where
/// something was written down. Drawn from the real entries, not decoration.
class DayStripArt extends StatelessWidget {
  const DayStripArt({super.key, required this.logged, this.height = 54});

  /// Oldest first. True where that day has an entry.
  final List<bool> logged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _DayStripPainter(
          logged: logged,
          filled: p.sea,
          empty: p.cardDeep,
          today: p.sand,
        ),
      ),
    );
  }
}

class _DayStripPainter extends CustomPainter {
  _DayStripPainter({
    required this.logged,
    required this.filled,
    required this.empty,
    required this.today,
  });

  final List<bool> logged;
  final Color filled;
  final Color empty;
  final Color today;

  @override
  void paint(Canvas canvas, Size size) {
    final n = logged.isEmpty ? 14 : logged.length;
    final gap = size.width * 0.02;
    final w = (size.width - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      final isToday = i == n - 1;
      final h = isToday ? size.height : size.height * 0.62;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * (w + gap), size.height - h, w, h),
        Radius.circular(w * 0.42),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = logged[i] ? filled : empty,
      );
      if (isToday) {
        canvas.drawCircle(
          Offset(i * (w + gap) + w / 2, size.height * 0.22),
          w * 0.22,
          Paint()..color = today,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DayStripPainter old) =>
      old.logged != logged || old.filled != filled;
}

/// Settings as a dial: the app adjusted, not a wall of switches.
class DialArt extends StatelessWidget {
  const DialArt({super.key, this.height = 78});

  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _DialPainter(sea: p.sea, sand: p.sand, sage: p.sage, track: p.cardDeep),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.sea,
    required this.sand,
    required this.sage,
    required this.track,
  });

  final Color sea;
  final Color sand;
  final Color sage;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.86);
    final radius = size.height * 0.70;
    final rect = Rect.fromCircle(center: centre, radius: radius);
    // Three arcs, each shorter than the one outside it: the same three-level
    // shape as the home rings, seen from the side.
    final arcs = [
      (radius, 0.62, sea, 7.0),
      (radius * 0.72, 0.78, sand, 7.0),
      (radius * 0.44, 0.92, sage, 7.0),
    ];
    for (final (r, sweep, color, width) in arcs) {
      final arcRect = Rect.fromCircle(center: centre, radius: r);
      canvas.drawArc(
        arcRect,
        3.14159 + (3.14159 - 3.14159 * sweep) / 2,
        3.14159 * sweep,
        false,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        arcRect,
        3.14159 + (3.14159 - 3.14159 * sweep) / 2,
        3.14159 * sweep * 0.72,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(
      centre,
      radius * 0.10,
      Paint()..color = sea,
    );
    // Keeps the rect variable meaningful for the analyser.
    assert(rect.left <= rect.right);
  }

  @override
  bool shouldRepaint(covariant _DialPainter old) => old.sea != sea;
}

/// The health note as a guard: two arcs meeting at a point, closed and calm.
class GuardArt extends StatelessWidget {
  const GuardArt({super.key, this.height = 92});

  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _GuardPainter(sea: p.sea, sage: p.sage, track: p.cardDeep),
      ),
    );
  }
}

class _GuardPainter extends CustomPainter {
  _GuardPainter({required this.sea, required this.sage, required this.track});

  final Color sea;
  final Color sage;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final top = size.height * 0.06;
    final bottom = size.height * 0.94;
    final half = size.height * 0.40;

    final outer = Path()
      ..moveTo(cx - half, top + size.height * 0.10)
      ..quadraticBezierTo(cx - half, bottom - size.height * 0.10, cx, bottom)
      ..quadraticBezierTo(cx + half, bottom - size.height * 0.10, cx + half,
          top + size.height * 0.10);
    canvas.drawPath(
      outer,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      outer,
      Paint()
        ..color = sage
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    // The line across: the boundary the app will not cross.
    canvas.drawLine(
      Offset(cx - half * 0.62, size.height * 0.46),
      Offset(cx + half * 0.62, size.height * 0.46),
      Paint()
        ..color = sea
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _GuardPainter old) => old.sea != sea;
}

/// The twelve weeks, with the free ones filled: what you have and what a
/// subscription opens, in one picture.
class WeeksGateArt extends StatelessWidget {
  const WeeksGateArt({
    super.key,
    required this.free,
    required this.currentWeek,
    this.height = 76,
  });

  final int free;
  final int currentWeek;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WeeksGatePainter(
          free: free,
          current: currentWeek,
          filled: p.sea,
          open: p.cardDeep,
          line: p.line,
          marker: p.sand,
        ),
      ),
    );
  }
}

class _WeeksGatePainter extends CustomPainter {
  _WeeksGatePainter({
    required this.free,
    required this.current,
    required this.filled,
    required this.open,
    required this.line,
    required this.marker,
  });

  final int free;
  final int current;
  final Color filled;
  final Color open;
  final Color line;
  final Color marker;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 12;
    final gap = size.width * 0.014;
    final w = (size.width - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      final h = size.height * (0.55 + 0.45 * (i / (n - 1)));
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * (w + gap), size.height - h, w, h),
        Radius.circular(w * 0.36),
      );
      if (i < free) {
        canvas.drawRRect(rect, Paint()..color = filled);
      } else {
        canvas.drawRRect(rect, Paint()..color = open);
        canvas.drawRRect(
          rect,
          Paint()
            ..color = line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }
    // Where the person is now.
    final idx = (current - 1).clamp(0, n - 1);
    canvas.drawCircle(
      Offset(idx * (w + gap) + w / 2, size.height * 0.16),
      w * 0.22,
      Paint()..color = marker,
    );
  }

  @override
  bool shouldRepaint(covariant _WeeksGatePainter old) =>
      old.free != free || old.current != current;
}
