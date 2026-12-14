import 'dart:math';
import 'package:flutter/material.dart';

/// Cursify-inspired Snowflake Cursor / Touch Trail Overlay.
/// Spawns delicate 6-branch crystalline snowflakes on pointer hover or drag,
/// drifting downward with gentle lateral sway and shrinking until disappearing.
class SnowflakeCursorOverlay extends StatefulWidget {
  final Widget child;
  final bool isDark;

  const SnowflakeCursorOverlay({
    super.key,
    required this.child,
    required this.isDark,
  });

  @override
  State<SnowflakeCursorOverlay> createState() => _SnowflakeCursorOverlayState();
}

class _SnowflakeParticle {
  double x;
  double y;
  double vx;
  double vy;
  int lifeSpan;
  final int initialLifeSpan;
  double rotation;
  final double vr;
  final double baseRadius;

  _SnowflakeParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.lifeSpan,
    required this.rotation,
    required this.vr,
    required this.baseRadius,
  }) : initialLifeSpan = lifeSpan;
}

class _SnowflakeCursorOverlayState extends State<SnowflakeCursorOverlay>
    with SingleTickerProviderStateMixin {
  static const int _maxParticles = 90;
  final List<_SnowflakeParticle> _particles = [];
  final Random _rng = Random();
  late final AnimationController _ticker;
  DateTime _lastSpawn = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onTick);
  }

  void _onTick() {
    if (_particles.isEmpty) {
      if (_ticker.isAnimating) _ticker.stop();
      return;
    }

    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.x += p.vx;
      p.y += p.vy;
      p.vx += ((_rng.nextBool() ? 1 : -1) * 2.0) / 75.0;
      p.vy -= _rng.nextDouble() / 300.0;
      p.rotation += p.vr;
      p.lifeSpan -= 1;
      if (p.lifeSpan <= 0) {
        _particles.removeAt(i);
      }
    }
    // Repaint driven by the ticker (painter `repaint:`), no widget rebuild.
  }

  void _spawnAt(Offset pos) {
    final now = DateTime.now();
    if (now.difference(_lastSpawn).inMilliseconds < 22) return;
    _lastSpawn = now;

    if (_particles.length >= _maxParticles) {
      _particles.removeAt(0);
    }

    _particles.add(
      _SnowflakeParticle(
        x: pos.dx,
        y: pos.dy,
        vx: (_rng.nextBool() ? 1 : -1) * (_rng.nextDouble() * 0.55),
        vy: 0.95 + _rng.nextDouble() * 0.95,
        lifeSpan: 80 + _rng.nextInt(55),
        rotation: _rng.nextDouble() * pi * 2,
        vr: (_rng.nextDouble() - 0.5) * 0.035,
        baseRadius: 6.5 + _rng.nextDouble() * 4.5,
      ),
    );

    if (!_ticker.isAnimating) {
      _ticker.repeat();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerHover: (e) => _spawnAt(e.localPosition),
      onPointerMove: (e) => _spawnAt(e.localPosition),
      onPointerDown: (e) => _spawnAt(e.localPosition),
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SnowflakePainter(
                    particles: _particles,
                    isDark: widget.isDark,
                    repaint: _ticker,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SnowflakePainter extends CustomPainter {
  final List<_SnowflakeParticle> particles;
  final bool isDark;

  _SnowflakePainter({required this.particles, required this.isDark, super.repaint});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final scale = (p.lifeSpan / p.initialLifeSpan).clamp(0.0, 1.0);
      final alpha = (scale * 1.3).clamp(0.0, 0.92);
      final r = p.baseRadius * scale;
      if (r < 0.8) continue;

      final color = isDark
          ? const Color(0xFFE0F2FE).withValues(alpha: alpha)
          : const Color(0xFF38BDF8).withValues(alpha: alpha * 0.9);

      final paint = Paint()
        ..color = color
        ..strokeWidth = max(1.0, r * 0.14)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rotation);

      for (int arm = 0; arm < 6; arm++) {
        canvas.save();
        canvas.rotate(arm * pi / 3);
        canvas.drawLine(Offset.zero, Offset(0, -r), paint);

        // Inner V-branch
        final innerY = -r * 0.48;
        final innerLen = r * 0.28;
        canvas.drawLine(Offset(0, innerY), Offset(-innerLen * 0.7, innerY - innerLen * 0.7), paint);
        canvas.drawLine(Offset(0, innerY), Offset(innerLen * 0.7, innerY - innerLen * 0.7), paint);

        // Outer V-branch
        final outerY = -r * 0.78;
        final outerLen = r * 0.22;
        canvas.drawLine(Offset(0, outerY), Offset(-outerLen * 0.7, outerY - outerLen * 0.7), paint);
        canvas.drawLine(Offset(0, outerY), Offset(outerLen * 0.7, outerY - outerLen * 0.7), paint);
        canvas.restore();
      }

      canvas.drawCircle(
        Offset.zero,
        max(1.0, r * 0.14),
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SnowflakePainter oldDelegate) => true;
}
