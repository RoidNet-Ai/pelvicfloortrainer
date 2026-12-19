import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The app's motion vocabulary: a small, fixed set of durations and curves, so
/// nothing animates at a speed someone invented on the spot.
///
/// Three rules ride with it. Every movement ends at rest: nothing loops, so a
/// screen that has settled draws no frames. Nothing animates while the app is
/// in the background ([MotionGate] mutes every ticker). And every duration
/// collapses to zero when the phone asks for reduced motion, because a health
/// app that ignores that setting hurts the people who need it most.
class Motion {
  const Motion._();

  static const Duration quick = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 520);
  static const Duration reveal = Duration(milliseconds: 760);

  /// A page arriving, and a page being covered.
  static const Duration route = Duration(milliseconds: 340);
  static const Duration routeOut = Duration(milliseconds: 240);

  /// One breath in, and the same out again. Slow on purpose: a resting body,
  /// not a loading spinner. It plays once, then the picture is still.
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

/// The primary control answers the thumb: it gives a few percent under the
/// press and comes back to rest when the finger lifts. It watches the pointer
/// rather than claiming the tap, so the button underneath still gets its tap.
class PressFeedback extends StatefulWidget {
  const PressFeedback({
    super.key,
    required this.child,
    this.depth = 0.035,
  });

  final Widget child;

  /// How far the control shrinks under the finger, as a fraction of its size.
  final double depth;

  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.quick,
    reverseDuration: Motion.quick,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent _) {
    if (Motion.reduced(context)) return;
    _c.forward();
  }

  void _release() {
    if (_c.value == 0) return;
    _c.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: _down,
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Transform.scale(
          scale: 1 - widget.depth * Curves.easeOut.transform(_c.value),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// A pushed screen arrives: it rises the last few pixels and settles into its
/// size while it fades in, and the screen it covers steps back a little. No
/// sideways slide, so the movement reads as depth rather than as a carousel.
Page<void> appPage(Widget child) {
  return CustomTransitionPage<void>(
    child: child,
    transitionDuration: Motion.route,
    reverseTransitionDuration: Motion.routeOut,
    transitionsBuilder: (context, animation, secondary, child) {
      if (Motion.reduced(context)) return child;
      return ColoredBox(
        // The page carries its own ground while it settles, so the edges of a
        // shrinking page never show the window behind it.
        color: Theme.of(context).scaffoldBackgroundColor,
        child: PageRise(
          animation: animation,
          secondary: secondary,
          child: child,
        ),
      );
    },
  );
}

/// The arrival itself, kept as its own widget so a test can watch it.
class PageRise extends StatelessWidget {
  const PageRise({
    super.key,
    required this.animation,
    required this.secondary,
    required this.child,
  });

  /// 0 while the page is off screen, 1 when it has fully arrived.
  final Animation<double> animation;

  /// 0 while this page is on top, 1 when another page has covered it.
  final Animation<double> secondary;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondary]),
      builder: (context, _) {
        final arrive = Motion.enter.transform(animation.value.clamp(0.0, 1.0));
        final covered = Motion.enter.transform(secondary.value.clamp(0.0, 1.0));
        final scale = (0.965 + 0.035 * arrive) * (1 - 0.015 * covered);
        final lift = 18 * (1 - arrive) - 10 * covered;
        return Opacity(
          opacity: arrive,
          child: Transform.translate(
            offset: Offset(0, lift),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}

/// One slow breath on any widget, then it rests: in, out, still. It is the
/// same movement as the hero rings, for pictures that should feel alive
/// rather than decorated. Reduce motion keeps the picture still.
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
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _started = true;
      if (_c.isAnimating) _c.stop();
      _c.value = 0;
      return;
    }
    if (_started) return;
    _started = true;
    _breathe();
  }

  Future<void> _breathe() async {
    await _c.forward();
    if (!mounted) return;
    await _c.reverse();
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
/// session timer. One breath, then still. Reduce motion parks it.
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
