import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/aura_providers.dart';
import '../network/api_client.dart';

/// Animated Favorite Heart Button with spring bounce & 6 radial burst sparks.
class FavoriteHeartButton extends ConsumerStatefulWidget {
  final int productId;
  final double size;

  const FavoriteHeartButton({
    super.key,
    required this.productId,
    this.size = 38,
  });

  @override
  ConsumerState<FavoriteHeartButton> createState() => _FavoriteHeartButtonState();
}

class _FavoriteHeartButtonState extends ConsumerState<FavoriteHeartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _saving = false;

  Future<void> _handleTap() async {
    if (_saving) return;
    if (ref.read(userProfileProvider) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Хадгалахын тулд нэвтэрнэ үү.')),
      );
      ref.read(navIndexProvider.notifier).state = 3;
      return;
    }
    final scope = ProviderScope.containerOf(context, listen: false);
    _saving = true;
    try {
      final saved = await scope.read(favoritesProvider.future);
      final existing = saved[widget.productId];
      await scope.read(apiClientProvider).setFavorite(widget.productId, existing);
      scope.invalidate(favoritesProvider);
      if (mounted && existing == null) _controller.forward(from: 0);
    } catch (e) {
      scope.invalidate(favoritesProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e, 'Хадгалсан жагсаалтаа шинэчилж чадсангүй.'))),
      );
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFavorite = ref.watch(favoritesProvider).valueOrNull?.containsKey(widget.productId) ?? false;
    return GestureDetector(
      onTap: _handleTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _controller,
              builder: (_, __) {
                if (!_controller.isAnimating) return const SizedBox.shrink();
                return CustomPaint(
                  size: Size(widget.size * 1.6, widget.size * 1.6),
                  painter: _HeartBurstPainter(progress: _controller.value),
                );
              },
            ),
            AnimatedScale(
              scale: isFavorite ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.elasticOut,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF140B07).withValues(alpha: 0.68),
                  border: Border.all(
                    color: isFavorite
                        ? const Color(0xFFF43F5E).withValues(alpha: 0.7)
                        : Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Icon(
                  isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  size: widget.size * 0.48,
                  color: isFavorite ? const Color(0xFFF43F5E) : const Color(0xFFFAF3EA),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeartBurstPainter extends CustomPainter {
  final double progress;

  _HeartBurstPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width * 0.45;
    final alpha = (1.0 - progress).clamp(0.0, 1.0);
    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < 6; i++) {
      final angle = i * (pi / 3) - pi / 6;
      final dist = maxR * Curves.easeOutCubic.transform(progress);
      final pos = center + Offset(cos(angle) * dist, sin(angle) * dist);
      paint.color = (i.isEven ? const Color(0xFFF43F5E) : const Color(0xFFE4B278))
          .withValues(alpha: alpha);
      canvas.drawCircle(pos, 3.2 * (1 - progress * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeartBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
