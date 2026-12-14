import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/aura_theme.dart';

/// Single source of truth for AURA's motion: every screen shares this rhythm.
abstract final class AuraMotion {
  static const quick = Duration(milliseconds: 200);
  static const reveal = Duration(milliseconds: 620);
  static const page = Duration(milliseconds: 560);
  static const pageBack = Duration(milliseconds: 420);
  static const stagger = Duration(milliseconds: 70);

  /// Fast start, long soft landing — the main curve for things arriving.
  static const enter = Cubic(0.16, 1, 0.3, 1);
  static const exit = Curves.easeInCubic;

  /// Overshoots a little and settles, like a real spring.
  static const spring = SpringCurve();
  static const springTime = Duration(milliseconds: 560);

  /// True when the OS asks apps to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;

  /// Shared hero tag for a product photo; null (no hero) without an id.
  static String? productTag(Map<String, dynamic> product) =>
      product['id'] == null ? null : 'product-photo-${product['id']}';
}

/// Plays once, the first time the child scrolls into the viewport.
///
/// The child is kept alive afterwards, so scrolling away and back (or a data
/// refresh) never replays the animation.
class RevealOnScroll extends StatefulWidget {
  const RevealOnScroll({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 36,
    this.beginScale = 0.96,
  });

  final Widget child;
  final Duration delay;
  final double offset;
  final double beginScale;

  @override
  State<RevealOnScroll> createState() => _RevealOnScrollState();
}

class _RevealOnScrollState extends State<RevealOnScroll>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: widget.delay + AuraMotion.reveal,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _ctrl,
    curve: Interval(
      widget.delay.inMilliseconds /
          (widget.delay + AuraMotion.reveal).inMilliseconds,
      1,
      curve: AuraMotion.enter,
    ),
  );
  ScrollPosition? _position;
  bool _checkScheduled = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.sizeOf(context); // re-check when the window is resized
    if (AuraMotion.reduced(context)) _ctrl.value = 1;
    final next = Scrollable.maybeOf(context)?.position;
    if (next != _position) {
      _position?.removeListener(_scheduleCheck);
      _position = next;
      if (_ctrl.isDismissed) _position?.addListener(_scheduleCheck);
    }
  }

  /// Scroll listeners fire before layout, so measure once the frame is done.
  void _scheduleCheck() {
    if (_checkScheduled || !_ctrl.isDismissed) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      _check();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _check() {
    if (!mounted || !_ctrl.isDismissed) return;
    final box = context.findRenderObject() as RenderBox?;
    final viewport =
        Scrollable.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return;
    if (viewport != null && viewport.hasSize) {
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (top > viewport.size.height * 0.94) return;
    }
    _position?.removeListener(_scheduleCheck);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleCheck);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _scheduleCheck();
    return FadeTransition(
      opacity: _t,
      child: AnimatedBuilder(
        animation: _t,
        child: widget.child,
        builder: (_, child) {
          final t = _t.value;
          return Transform.translate(
            offset: Offset(0, (1 - t) * widget.offset),
            child: Transform.scale(
              scale: widget.beginScale + (1 - widget.beginScale) * t,
              child: child,
            ),
          );
        },
      ),
    );
  }
}

/// Headline whose words rise one after another from behind a soft edge.
class RevealText extends StatefulWidget {
  const RevealText(
    this.text, {
    super.key,
    required this.style,
    this.delay = Duration.zero,
  });

  final String text;
  final TextStyle style;
  final Duration delay;

  @override
  State<RevealText> createState() => _RevealTextState();
}

class _RevealTextState extends State<RevealText>
    with SingleTickerProviderStateMixin {
  late final List<String> _words = widget.text.split(' ');
  late final Duration _total = widget.delay +
      AuraMotion.stagger * (_words.length - 1) +
      AuraMotion.reveal;
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: _total);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AuraMotion.reduced(context)) {
      _ctrl.value = 1;
    } else if (_ctrl.isDismissed) {
      _ctrl.forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _word(int i) {
    final total = _total.inMilliseconds;
    final start = (widget.delay + AuraMotion.stagger * i).inMilliseconds;
    final t = CurveTween(
      curve: Interval(
        start / total,
        (start + AuraMotion.reveal.inMilliseconds) / total,
        curve: AuraMotion.enter,
      ),
    ).animate(_ctrl);
    return FadeTransition(
      opacity: t,
      child: SlideTransition(
        position:
            Tween(begin: const Offset(0, 0.7), end: Offset.zero).animate(t),
        child: Text(_words[i], style: widget.style),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: Wrap(
        spacing: (widget.style.fontSize ?? 16) * 0.24,
        children: [for (int i = 0; i < _words.length; i++) _word(i)],
      ),
    );
  }
}

/// Drifts its (slightly enlarged) child against the scroll for depth.
class ParallaxBox extends StatelessWidget {
  const ParallaxBox({super.key, required this.child, this.amount = 0.12});

  final Widget child;

  /// Share of the box height the child may travel in each direction.
  final double amount;

  @override
  Widget build(BuildContext context) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null || AuraMotion.reduced(context)) return child;
    return Flow(
      clipBehavior: Clip.hardEdge,
      delegate: _ParallaxDelegate(scrollable, context, amount),
      children: [child],
    );
  }
}

/// Runs at paint time only, so scrolling never rebuilds or lays out the photo.
class _ParallaxDelegate extends FlowDelegate {
  _ParallaxDelegate(this.scrollable, this.item, this.amount)
      : super(repaint: scrollable.position);

  final ScrollableState scrollable;
  final BuildContext item;
  final double amount;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(constraints.biggest);

  @override
  void paintChildren(FlowPaintingContext context) {
    final size = context.size;
    final view = scrollable.context.findRenderObject() as RenderBox?;
    final box = item.findRenderObject() as RenderBox?;
    var p = 0.0;
    if (view != null && view.hasSize && box != null && box.attached) {
      final centre =
          box.localToGlobal(size.center(Offset.zero), ancestor: view).dy;
      p = ((centre / view.size.height) * 2 - 1).clamp(-1.0, 1.0);
    }
    final scale = 1 + amount * 2;
    context.paintChild(
      0,
      transform: Matrix4.identity()
        ..setEntry(0, 0, scale)
        ..setEntry(1, 1, scale)
        ..setEntry(0, 3, -size.width * amount)
        ..setEntry(1, 3, -size.height * amount - p * amount * size.height),
    );
  }

  @override
  bool shouldRepaint(_ParallaxDelegate old) =>
      old.scrollable != scrollable || old.item != item || old.amount != amount;
}

/// One child of an entrance sequence driven by the enclosing route.
class RouteStagger extends StatelessWidget {
  const RouteStagger({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)?.animation;
    if (route == null || AuraMotion.reduced(context)) return child;
    final start = (0.30 + index * 0.06).clamp(0.0, 0.6);
    final t = CurveTween(curve: Interval(start, 1, curve: Curves.easeOutCubic))
        .animate(route);
    return FadeTransition(
      opacity: t,
      child: SlideTransition(
        position:
            Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(t),
        child: child,
      ),
    );
  }
}

class SpringCurve extends Curve {
  const SpringCurve();

  @override
  double transformInternal(double t) =>
      1 - math.exp(-6.5 * t) * math.cos(2.6 * math.pi * t);
}

/// A quick springy pulse every time [trigger] changes.
class SpringPop extends StatefulWidget {
  const SpringPop({
    super.key,
    required this.trigger,
    required this.child,
    this.amount = 0.16,
  });

  final Object? trigger;
  final double amount;
  final Widget child;

  @override
  State<SpringPop> createState() => _SpringPopState();
}

class _SpringPopState extends State<SpringPop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this, duration: AuraMotion.springTime, value: 1);

  @override
  void didUpdateWidget(SpringPop old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && !AuraMotion.reduced(context)) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      child: widget.child,
      builder: (_, child) {
        final t = _ctrl.value;
        final wave = math.exp(-4 * t) * math.sin(3 * math.pi * t);
        return Transform.scale(scale: 1 + widget.amount * wave, child: child);
      },
    );
  }
}

/// Dips while held and springs back on release.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor:
          widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: widget.onTap == null ? null : (_) => _set(false),
        onTapCancel: widget.onTap == null ? null : () => _set(false),
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: AuraMotion.of(context,
              _down ? const Duration(milliseconds: 90) : AuraMotion.springTime),
          curve: _down ? Curves.easeOut : AuraMotion.spring,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Eases to its child's new height; jumps when motion is reduced.
class SmoothHeight extends StatelessWidget {
  const SmoothHeight({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AuraMotion.reduced(context)) return child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 400),
      curve: AuraMotion.enter,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}

/// Grows its child in, and collapses it when [present] turns false.
class Presence extends StatefulWidget {
  const Presence({
    super.key,
    required this.present,
    required this.onGone,
    required this.child,
  });

  final bool present;
  final VoidCallback onGone;
  final Widget child;

  @override
  State<Presence> createState() => _PresenceState();
}

class _PresenceState extends State<Presence>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380))
    ..addStatusListener((s) {
      if (s.isDismissed) _reportGone();
    });
  late final Animation<double> _t = CurvedAnimation(
      parent: _ctrl,
      curve: AuraMotion.enter,
      reverseCurve: Curves.easeInOutCubic);

  bool _started = false;

  /// After the frame: without motion this can fire in the middle of a build.
  void _reportGone() {
    if (widget.present) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.present) widget.onGone();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.present) {
      // Scrolled away while leaving: nothing left to show.
      _reportGone();
    } else if (AuraMotion.reduced(context)) {
      _ctrl.value = 1;
    } else {
      _ctrl.forward();
    }
  }

  @override
  void didUpdateWidget(Presence old) {
    super.didUpdateWidget(old);
    if (old.present == widget.present) return;
    _ctrl.duration = AuraMotion.of(context, const Duration(milliseconds: 380));
    widget.present ? _ctrl.forward() : _ctrl.reverse();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _t,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _t,
        child: SlideTransition(
          position:
              Tween(begin: const Offset(0.12, 0), end: Offset.zero).animate(_t),
          child: IgnorePointer(ignoring: !widget.present, child: widget.child),
        ),
      ),
    );
  }
}

/// Warm light sweeping over placeholder shapes while data loads.
class AuraShimmer extends StatelessWidget {
  const AuraShimmer({super.key, required this.child});

  final Widget child;

  /// A rounded placeholder; bounded by its parent unless sized.
  static Widget block(BuildContext context,
      {double? height, double? width, double radius = 14}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: height,
      width: width ?? double.infinity,
      decoration: BoxDecoration(
        color: isDark ? AuraColors.darkElevated : AuraColors.lightMuted,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ачаалж байна',
      child: AuraMotion.reduced(context)
          ? child
          : Animate(
              onPlay: (c) => c.repeat(),
              effects: [
                ShimmerEffect(
                  duration: 1400.ms,
                  color: AuraColors.caramelAccent.withValues(alpha: 0.28),
                ),
              ],
              child: child,
            ),
    );
  }
}
