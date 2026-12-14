import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../motion/aura_motion.dart';
import 'aura_image.dart';

/// Launches a parabolic quadratic Bézier thumbnail flying from a tapped card
/// directly up into the target Cart button key.
class FlyToCartLayer {
  /// Ticks when a thumbnail lands, so the cart button can react to it.
  static final landings = ValueNotifier<int>(0);

  static void launch({
    required BuildContext context,
    required Offset startGlobalPos,
    required GlobalKey cartTargetKey,
    required String imageUrl,
  }) {
    HapticFeedback.lightImpact();
    if (AuraMotion.reduced(context)) return;
    final overlay = Overlay.of(context);
    final targetContext = cartTargetKey.currentContext;
    Offset endPos = Offset(MediaQuery.of(context).size.width - 52, 48);

    if (targetContext != null) {
      final box = targetContext.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final topLeft = box.localToGlobal(Offset.zero);
        endPos = topLeft + Offset(box.size.width / 2, box.size.height / 2);
      }
    }

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _FlyingThumbnail(
        start: startGlobalPos,
        end: endPos,
        imageUrl: imageUrl,
        onComplete: () {
          entry.remove();
          landings.value++;
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _FlyingThumbnail extends StatefulWidget {
  final Offset start;
  final Offset end;
  final String imageUrl;
  final VoidCallback onComplete;

  const _FlyingThumbnail({
    required this.start,
    required this.end,
    required this.imageUrl,
    required this.onComplete,
  });

  @override
  State<_FlyingThumbnail> createState() => _FlyingThumbnailState();
}

class _FlyingThumbnailState extends State<_FlyingThumbnail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Elevated control point for graceful upward parabolic arc
    final control = Offset(
      (widget.start.dx + widget.end.dx) / 2,
      min(widget.start.dy, widget.end.dy) - 120,
    );

    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) {
        final t = Curves.easeInOutCubic.transform(_controller.value);
        final oneMinusT = 1.0 - t;
        final x = oneMinusT * oneMinusT * widget.start.dx +
            2 * oneMinusT * t * control.dx +
            t * t * widget.end.dx;
        final y = oneMinusT * oneMinusT * widget.start.dy +
            2 * oneMinusT * t * control.dy +
            t * t * widget.end.dy;
        final scale = 1.0 - 0.58 * t;
        final opacity = t > 0.85 ? (1.0 - (t - 0.85) / 0.15).clamp(0.0, 1.0) : 1.0;

        return Positioned(
          left: x - 24,
          top: y - 24,
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                child: child,
              ),
            ),
          ),
        );
      },
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFD89652), width: 2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFD89652).withValues(alpha: 0.45),
              blurRadius: 14,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: AuraImage(url: widget.imageUrl, width: 48, height: 48),
      ),
    );
  }
}
