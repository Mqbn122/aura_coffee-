import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../motion/aura_motion.dart';

/// Living backdrop: crema folding on the GPU, golden motes rising like steam,
/// and a warm light that trails the pointer or finger.
///
/// Repaints at ~30 fps on its own layer, never rebuilds [child], and stops
/// completely when hidden or when the system asks for reduced motion.
class AuraBackground extends StatefulWidget {
  const AuraBackground({super.key, required this.child, this.shift = 0});

  final Widget child;

  /// Where the folds sit; change it (e.g. per tab) and they glide there.
  final double shift;

  static Future<ui.FragmentProgram?>? _program;

  static Future<ui.FragmentProgram?> load() => _program ??= _load();

  static Future<ui.FragmentProgram?> _load() async {
    try {
      return await ui.FragmentProgram.fromAsset('shaders/aura_flow.frag');
    } catch (e) {
      debugPrint('AuraBackground: shader unavailable ($e)');
      return null; // The painter falls back to a still gradient.
    }
  }

  @override
  State<AuraBackground> createState() => _AuraBackgroundState();
}

class _AuraBackgroundState extends State<AuraBackground>
    with SingleTickerProviderStateMixin {
  final _scene = _Scene();
  late final Ticker _ticker = createTicker(_tick);
  ui.FragmentShader? _shader;
  Duration _last = Duration.zero;
  Duration _started = Duration.zero;
  bool _placed = false;

  @override
  void initState() {
    super.initState();
    AuraBackground.load().then((program) {
      if (!mounted || program == null) return;
      setState(() => _shader = program.fragmentShader());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scene.darkTarget = Theme.of(context).brightness == Brightness.dark ? 1 : 0;
    _scene.shiftTarget = widget.shift;
    final still = AuraMotion.reduced(context);
    if (!_placed || still) {
      _placed = true;
      _scene
        ..dark = _scene.darkTarget
        ..shift = _scene.shiftTarget;
    }
    if (still) {
      if (_ticker.isActive) _ticker.stop();
      _scene.still();
    } else if (!_ticker.isActive) {
      _started = Duration(microseconds: (_scene.time * 1e6).round());
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(AuraBackground old) {
    super.didUpdateWidget(old);
    _scene.shiftTarget = widget.shift;
    if (AuraMotion.reduced(context)) {
      _scene.shift = widget.shift;
      _scene.still();
    }
  }

  void _tick(Duration elapsed) {
    final dt = elapsed - _last;
    if (dt < const Duration(milliseconds: 30)) return;
    _last = elapsed;
    // A long pause (hidden tab) must not make everything jump.
    final seconds = math.min(dt.inMicroseconds / 1e6, 0.1);
    _scene.advance((_started + elapsed).inMicroseconds / 1e6, seconds);
  }

  void _point(PointerEvent e) => _scene.pointerTarget = e.localPosition;

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerHover: _point,
      onPointerDown: _point,
      onPointerMove: _point,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                isComplex: true,
                willChange: true,
                painter: _BackdropPainter(_scene, _shader),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

/// Everything that moves, eased toward its targets once per tick.
class _Scene extends ChangeNotifier {
  double time = 0;
  double dark = 1, darkTarget = 1;
  double shift = 0, shiftTarget = 0;
  Offset? pointer, pointerTarget;

  void advance(double now, double dt) {
    time = now;
    double ease(double rate) => 1 - math.exp(-rate * dt);
    dark += (darkTarget - dark) * ease(5);
    shift += (shiftTarget - shift) * ease(2.2);
    final target = pointerTarget;
    if (target != null) {
      pointer = Offset.lerp(pointer ?? target, target, ease(4.5));
    }
    notifyListeners();
  }

  void still() => notifyListeners();
}

class _Mote {
  const _Mote(this.x, this.y, this.depth, this.phase);

  final double x, y, depth, phase;
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.scene, this.shader) : super(repaint: scene);

  final _Scene scene;
  final ui.FragmentShader? shader;

  static const _darkBase = Color(0xFF120904);
  static const _darkMid = Color(0xFF3A1C0B);
  static const _darkGlow = Color(0xFFE6A85C);
  static const _lightBase = Color(0xFFF9F3EA);
  static const _lightMid = Color(0xFFE9CFAE);
  static const _lightGlow = Color(0xFFD08A45);

  static final List<_Mote> _motes = () {
    final rng = math.Random(7);
    return List.generate(
      34,
      (_) => _Mote(rng.nextDouble(), rng.nextDouble(), rng.nextDouble(),
          rng.nextDouble() * 2 * math.pi),
    );
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final dark = scene.dark;
    final base = Color.lerp(_lightBase, _darkBase, dark)!;
    final mid = Color.lerp(_lightMid, _darkMid, dark)!;
    final glow = Color.lerp(_lightGlow, _darkGlow, dark)!;
    final t = scene.time;

    // Without a pointer the light wanders on its own.
    final light = scene.pointer ??
        Offset(size.width * (0.62 + 0.22 * math.sin(t * 0.23)),
            size.height * (0.36 + 0.18 * math.cos(t * 0.31)));

    final s = shader;
    if (s != null) {
      var i = 0;
      void put(double v) => s.setFloat(i++, v);
      put(size.width);
      put(size.height);
      put(t + 40); // Start from an already interesting moment.
      put(light.dx);
      put(light.dy);
      put(scene.shift);
      for (final c in [base, mid, glow]) {
        put(c.r);
        put(c.g);
        put(c.b);
      }
      put(0.62 + 0.38 * dark);
      canvas.drawRect(Offset.zero & size, Paint()..shader = s);
    } else {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.5, -0.4),
            radius: 1.2,
            colors: [Color.lerp(base, mid, 0.7)!, base],
          ).createShader(Offset.zero & size),
      );
    }
    _paintMotes(canvas, size, glow, light, t, dark);
  }

  void _paintMotes(Canvas canvas, Size size, Color glow, Offset light, double t,
      double dark) {
    final paint = Paint();
    final lean = (light - size.center(Offset.zero)) * 0.035;
    for (final m in _motes) {
      final speed = 0.006 + 0.016 * m.depth;
      final rise = (m.y - t * speed) % 1.0;
      final sway = math.sin(t * (0.25 + 0.2 * m.depth) + m.phase) * 22;
      final at =
          Offset(m.x * size.width + sway, rise * (size.height + 60) - 30) -
              lean * (0.3 + m.depth);
      final twinkle = 0.55 + 0.45 * math.sin(t * 0.9 + m.phase * 3);
      final reach = (1 - (at - light).distance / 320).clamp(0.0, 1.0);
      final fade = math.sin(rise * math.pi); // In from below, out at the top.
      final alpha = fade *
          twinkle *
          (0.16 + 0.22 * m.depth + 0.4 * reach) *
          (0.7 + 0.3 * dark);
      final r = 0.8 + 1.9 * m.depth;
      paint.color = glow.withValues(alpha: alpha * 0.10);
      canvas.drawCircle(at, r * 5, paint);
      paint.color = glow.withValues(alpha: alpha * 0.22);
      canvas.drawCircle(at, r * 2.4, paint);
      paint.color = glow.withValues(alpha: alpha);
      canvas.drawCircle(at, r, paint);
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.scene != scene || old.shader != shader;
}
