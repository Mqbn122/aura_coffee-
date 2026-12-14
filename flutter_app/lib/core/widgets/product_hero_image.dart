import 'package:flutter/material.dart';
import '../motion/aura_motion.dart';
import 'aura_image.dart';

/// The product photo, shared between a card and the product page. Tapping the
/// card makes this very image grow into the page header.
class ProductHeroImage extends StatelessWidget {
  const ProductHeroImage({
    super.key,
    required this.product,
    required this.url,
    this.cardRadius = 18,
    this.child,
  });

  final Map<String, dynamic> product;
  final String url;

  /// Corner radius on the card side; the page header is square.
  final double cardRadius;

  /// Shown at rest instead of the plain photo (zoom, parallax, …).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final resting = child ?? AuraImage(url: url, fit: BoxFit.cover);
    final tag = AuraMotion.productTag(product);
    if (tag == null) return resting;
    return Hero(
      tag: tag,
      flightShuttleBuilder: (_, animation, __, fromContext, toContext) {
        final radius = [fromContext, toContext]
            .map((c) =>
                c
                    .findAncestorWidgetOfExactType<ProductHeroImage>()
                    ?.cardRadius ??
                0)
            .reduce((a, b) => a > b ? a : b);
        return AnimatedBuilder(
          animation: animation,
          // `animation` is 0 at the card and 1 at the page, both ways.
          builder: (_, photo) => ClipRRect(
            borderRadius: BorderRadius.circular(radius * (1 - animation.value)),
            child: photo,
          ),
          child: SizedBox.expand(child: AuraImage(url: url, fit: BoxFit.cover)),
        );
      },
      child: resting,
    );
  }
}
