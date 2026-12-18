import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The app's motion vocabulary: a small, fixed set of durations and curves, so
/// nothing animates at a speed someone invented on the spot.
///
/// Two rules ride with it. Nothing animates while the app is in the background
/// ([MotionGate] mutes every ticker), and every duration collapses to zero when
/// the phone asks for reduced motion, because a health app that ignores that
/// setting hurts the people who need it most.
class Motion {
  const Motion._();

  static const Duration quick = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 520);
  static const Duration reveal = Duration(milliseconds: 760);

  /// One full breath in, and the same out again. Slow on purpose: a resting
  /// body, not a loading spinner.
  static const Duration breath = Duration(milliseconds: 2400);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve settle = Curves.easeOutBack;

  static bool reduced(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    return media?.disableAnimations ?? false;
  }

  static Duration d(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

/// Mutes every ticker while the app is not in front, so no frame is drawn for
/// a screen nobody is looking at.
class MotionGate extends StatefulWidget {
  const MotionGate({super.key, required this.child});

  final Widget child;

  @override
  State<MotionGate> createState() => _MotionGateState();
}

class _MotionGateState extends State<MotionGate> with WidgetsBindingObserver {
  bool _active = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active != _active) setState(() => _active = active);
  }

  @override
  Widget build(BuildContext context) =>
      TickerMode(enabled: _active, child: widget.child);
}

/// A number that moves to its new value instead of jumping to it.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.duration,
    this.curve,
    this.textAlign,
  });

  final double value;
  final String Function(double) format;
  final TextStyle? style;
  final Duration? duration;
  final Curve? curve;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: Motion.d(context, duration ?? Motion.slow),
      curve: curve ?? Motion.enter,
      builder: (context, v, _) =>
          Text(format(v), style: style, textAlign: textAlign),
    );
  }
}

/// A pushed screen arrives rather than appearing: a short fade with the
/// smallest lift, so the eye can follow where it came from.
Page<void> appPage(Widget child) {
  return CustomTransitionPage<void>(
    child: child,
    transitionDuration: Motion.base,
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondary, child) {
      if (Motion.reduced(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Motion.enter,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// A slow breath on any widget: the same movement as the hero rings, for
/// things that should feel alive rather than decorated.
class Breathing extends StatefulWidget {
  const Breathing({
    super.key,
    required this.child,
    this.amplitude = 0.015,
  });

  final Widget child;
  final double amplitude;

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.breath,
  )..repeat(reverse: true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      if (_c.isAnimating) _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.scale(
        scale: 1 + widget.amplitude * Curves.easeInOut.transform(_c.value),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// A block that arrives instead of appearing: it fades up and lifts the last
/// few pixels, 40 ms after the block before it.
class EnterFade extends StatefulWidget {
  const EnterFade({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<EnterFade> createState() => _EnterFadeState();
}

class _EnterFadeState extends State<EnterFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Motion.reveal);

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = (widget.index * 40).clamp(0, 320) / Motion.reveal.inMilliseconds;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = ((_c.value - start) / (1 - start)).clamp(0.0, 1.0);
        final curved = Curves.easeOutCubic.transform(t);
        return Opacity(
          opacity: curved,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - curved)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Art that is alive without costing frames: the picture is painted once,
/// isolated in its own layer, and the movement is a transform on that layer.
/// No repaint per frame, no layout, nothing that competes with a scroll or a
/// session timer. Reduce motion parks it.
class Live extends StatelessWidget {
  const Live({super.key, required this.child, this.amplitude = 0.012});

  final Widget child;
  final double amplitude;

  @override
  Widget build(BuildContext context) {
    return Breathing(
      amplitude: amplitude,
      child: RepaintBoundary(child: child),
    );
  }
}
