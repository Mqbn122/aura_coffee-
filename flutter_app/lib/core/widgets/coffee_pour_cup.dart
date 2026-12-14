import 'dart:math';
import 'package:flutter/material.dart';

/// Live animated overhead pouring coffee cup visualizer used inside ProductDetailSheet.
class CoffeePourCup extends StatefulWidget {
  final String temperature; // 'Халуун' | 'Хүйтэн'
  final String milkName;
  final String syrupName;
  final int extraShots;
  final double cupScale; // 0.88 small, 1.0 medium, 1.12 large
  final int pourTrigger;

  const CoffeePourCup({
    super.key,
    required this.temperature,
    required this.milkName,
    required this.syrupName,
    required this.extraShots,
    this.cupScale = 1.0,
    this.pourTrigger = 0,
  });

  @override
  State<CoffeePourCup> createState() => _CoffeePourCupState();
}

class _CoffeePourCupState extends State<CoffeePourCup>
    with TickerProviderStateMixin {
  late final AnimationController _pourCtrl;
  late final AnimationController _ambientCtrl;

  @override
  void initState() {
    super.initState();
    _pourCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..forward();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant CoffeePourCup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pourTrigger != widget.pourTrigger ||
        oldWidget.milkName != widget.milkName ||
        oldWidget.syrupName != widget.syrupName ||
        oldWidget.extraShots != widget.extraShots ||
        oldWidget.temperature != widget.temperature) {
      _pourCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pourCtrl.dispose();
    _ambientCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: widget.cupScale,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: SizedBox(
        width: 150,
        height: 168,
        child: AnimatedBuilder(
          animation: Listenable.merge([_pourCtrl, _ambientCtrl]),
          builder: (_, __) {
            return CustomPaint(
              painter: _CoffeePourPainter(
                pourProgress: Curves.easeInOutCubic.transform(_pourCtrl.value),
                ambientPhase: _ambientCtrl.value,
                hasIce: widget.temperature == 'Хүйтэн',
                hasMilk: !widget.milkName.toLowerCase().contains('сүүгүй'),
                syrupName: widget.syrupName,
                extraShots: widget.extraShots,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CoffeePourPainter extends CustomPainter {
  final double pourProgress;
  final double ambientPhase;
  final bool hasIce;
  final bool hasMilk;
  final String syrupName;
  final int extraShots;

  _CoffeePourPainter({
    required this.pourProgress,
    required this.ambientPhase,
    required this.hasIce,
    required this.hasMilk,
    required this.syrupName,
    required this.extraShots,
  });

  Color? get _syrupColor {
    final s = syrupName.toLowerCase();
    if (s.contains('карамель')) return const Color(0xFFC97A2B);
    if (s.contains('ваниль')) return const Color(0xFFE3B978);
    if (s.contains('самар')) return const Color(0xFF9B5B2A);
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;

    // 1. Espresso Spout at Top
    final spoutPaint = Paint()
      ..color = const Color(0xFFD8A36A).withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, 12), width: 32, height: 9), const Radius.circular(4)),
      spoutPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(cx - 8, 17)
        ..lineTo(cx - 4, 26)
        ..lineTo(cx + 4, 26)
        ..lineTo(cx + 8, 17)
        ..close(),
      spoutPaint,
    );

    // 2. Cup Path
    const cupTop = 52.0;
    const cupBottom = 152.0;
    const topHalfW = 42.0;
    const botHalfW = 30.0;

    final cupPath = Path()
      ..moveTo(cx - topHalfW, cupTop)
      ..lineTo(cx + topHalfW, cupTop)
      ..lineTo(cx + botHalfW, cupBottom - 10)
      ..quadraticBezierTo(cx + botHalfW, cupBottom, cx + botHalfW - 10, cupBottom)
      ..lineTo(cx - botHalfW + 10, cupBottom)
      ..quadraticBezierTo(cx - botHalfW, cupBottom, cx - botHalfW, cupBottom - 10)
      ..close();

    // 3. Animated Liquid Fill inside Cup
    final fillRatio = (0.64 + extraShots * 0.05).clamp(0.64, 0.86) * (0.55 + 0.45 * pourProgress);
    final cupHeight = cupBottom - cupTop;
    final liquidHeight = cupHeight * fillRatio;
    final liquidTop = cupBottom - liquidHeight;

    canvas.save();
    canvas.clipPath(cupPath);

    // Base Espresso Layer
    final espressoRatio = hasMilk ? (0.42 + extraShots * 0.08).clamp(0.42, 0.65) : 1.0;
    final syrupCol = _syrupColor;
    double currentBottom = cupBottom;

    if (syrupCol != null) {
      final h = liquidHeight * 0.14;
      canvas.drawRect(
        Rect.fromLTRB(cx - topHalfW, currentBottom - h, cx + topHalfW, currentBottom),
        Paint()..color = syrupCol,
      );
      currentBottom -= h;
    }

    final espressoH = (currentBottom - liquidTop) * espressoRatio;
    canvas.drawRect(
      Rect.fromLTRB(cx - topHalfW, currentBottom - espressoH, cx + topHalfW, currentBottom),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5A2B16), Color(0xFF2B1208)],
        ).createShader(Rect.fromLTRB(cx - topHalfW, currentBottom - espressoH, cx + topHalfW, currentBottom)),
    );
    currentBottom -= espressoH;

    if (hasMilk && currentBottom > liquidTop) {
      canvas.drawRect(
        Rect.fromLTRB(cx - topHalfW, liquidTop + 7, cx + topHalfW, currentBottom),
        Paint()..color = const Color(0xFFEFE0CF),
      );
    }

    // Golden Crema Foam Top Wave
    final waveOffset = sin(ambientPhase * pi * 2) * 2.2;
    final cremaPath = Path()
      ..moveTo(cx - topHalfW, liquidTop + 8)
      ..lineTo(cx - topHalfW, liquidTop + waveOffset)
      ..quadraticBezierTo(cx, liquidTop - 3 - waveOffset, cx + topHalfW, liquidTop + waveOffset)
      ..lineTo(cx + topHalfW, liquidTop + 8)
      ..close();
    canvas.drawPath(cremaPath, Paint()..color = const Color(0xFFD89652));

    // Floating Ice Cubes when Iced
    if (hasIce) {
      final icePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.34)
        ..style = PaintingStyle.fill;
      final iceBorder = Paint()
        ..color = Colors.white.withValues(alpha: 0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1;
      for (int i = 0; i < 3; i++) {
        final bob = sin(ambientPhase * pi * 2 + i * 1.9) * 2.5;
        final rect = Rect.fromCenter(
          center: Offset(cx - 16 + i * 16, liquidTop + 14 + bob),
          width: 12,
          height: 12,
        );
        canvas.save();
        canvas.translate(rect.center.dx, rect.center.dy);
        canvas.rotate((i - 1) * 0.25);
        final rrect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 12, height: 12),
          const Radius.circular(3),
        );
        canvas.drawRRect(rrect, icePaint);
        canvas.drawRRect(rrect, iceBorder);
        canvas.restore();
      }
    }
    canvas.restore();

    // 4. Overhead Pouring Stream (active during pourProgress < 0.85)
    if (pourProgress < 0.88) {
      final streamAlpha = pourProgress < 0.72 ? 0.95 : ((0.88 - pourProgress) / 0.16).clamp(0.0, 1.0);
      final streamTop = 26.0;
      final streamBot = liquidTop + 6;
      canvas.drawLine(
        Offset(cx, streamTop),
        Offset(cx, streamBot),
        Paint()
          ..color = (syrupCol ?? const Color(0xFF6B3118)).withValues(alpha: streamAlpha)
          ..strokeWidth = 4.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // 5. Rising Steam Wisps when Hot
    if (!hasIce) {
      final steamPaint = Paint()
        ..color = const Color(0xFFE4B278).withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 2; i++) {
        final sx = cx - 10 + i * 20;
        final shift = sin(ambientPhase * pi * 2 + i) * 4;
        final p = Path()
          ..moveTo(sx, cupTop - 6)
          ..quadraticBezierTo(sx + shift, cupTop - 16, sx - shift * 0.6, cupTop - 26);
        canvas.drawPath(p, steamPaint);
      }
    }

    // 6. Cup Glass Outline + AURA Crest Badge
    canvas.drawPath(
      cupPath,
      Paint()
        ..color = const Color(0xFFD8A36A).withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, 114), width: 42, height: 16),
      const Radius.circular(8),
    );
    canvas.drawRRect(badgeRect, Paint()..color = const Color(0xFF140B07).withValues(alpha: 0.78));
    canvas.drawRRect(
      badgeRect,
      Paint()
        ..color = const Color(0xFFD8A36A).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final tp = TextPainter(
      text: const TextSpan(
        text: 'AURA',
        style: TextStyle(
          color: Color(0xFFFAF3EA),
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, 114 - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _CoffeePourPainter oldDelegate) => true;
}
