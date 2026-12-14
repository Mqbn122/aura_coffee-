import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../layout/aura_layout.dart';
import '../state/aura_providers.dart';
import '../theme/aura_theme.dart';
import 'product_hero_image.dart';
import 'favorite_heart_button.dart';
import 'fly_to_cart_layer.dart';
import 'product_detail_sheet.dart';

/// Clean editorial coffee card matching the Live Web Preview 1:1
/// (No roast-level bar clutter; includes FavoriteHeartButton & FlyToCart animation).
class CoffeeCard extends ConsumerWidget {
  static const gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 280,
    mainAxisExtent: 270,
    mainAxisSpacing: 14,
    crossAxisSpacing: 14,
  );

  /// Larger cards when the app is a website.
  static SliverGridDelegate gridFor(BuildContext context) =>
      AuraLayout.isWide(context)
          ? const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 360,
              mainAxisExtent: 384,
              mainAxisSpacing: 22,
              crossAxisSpacing: 22,
            )
          : gridDelegate;

  final Map<String, dynamic> product;

  const CoffeeCard({super.key, required this.product});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final wide = AuraLayout.isWide(context);
    final available = product['is_available'] != false;
    final pid = (product['id'] as num?)?.toInt() ?? 0;
    final price = (product['base_price'] as num?)?.toInt() ?? 0;
    final imgUrl =
        product['image_url']?.toString() ?? 'assets/images/latte_art.jpg';

    return _HoverZoom(
      onTap: available ? () => showProductDetailSheet(context, product) : null,
      builder: (hovered) => AnimatedContainer(
        duration: _hoverDur,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: isDark ? AuraColors.darkSurface : AuraColors.lightSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: hovered
                ? AuraColors.amberGold.withValues(alpha: 0.55)
                : isDark
                    ? AuraColors.caramelAccent.withValues(alpha: 0.14)
                    : AuraColors.darkInk.withValues(alpha: 0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: hovered
                  ? AuraColors.amberGold.withValues(alpha: isDark ? 0.22 : 0.18)
                  : Colors.transparent,
              blurRadius: hovered ? 26 : 0,
              offset: Offset(0, hovered ? 12 : 0),
            ),
          ],
        ),
        padding: EdgeInsets.all(wide ? 14 : 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      // Photo zooms a bit more than the card for depth.
                      child: AnimatedScale(
                        scale: hovered ? 1.08 : 1,
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        child: SizedBox.expand(
                          child:
                              ProductHeroImage(product: product, url: imgUrl),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: FavoriteHeartButton(
                      productId: pid,
                      size: 34,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${product['brand'] ?? 'AURA'} · ${product['origin_country'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: wide ? 13 : 10.5,
                      color: isDark
                          ? AuraColors.warmMutedText
                          : AuraColors.mutedLightText,
                    ),
                  ),
                ),
                const Icon(Icons.star_rounded,
                    size: 12, color: AuraColors.amberGold),
                const SizedBox(width: 2),
                Text(
                  ratingLabel(product),
                  style: TextStyle(
                    fontSize: wide ? 13 : 10.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AuraColors.caramelAccent
                        : AuraColors.warmRoast,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              product['name']?.toString() ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.playfairDisplay(
                fontSize: wide ? 20 : 15,
                fontWeight: FontWeight.w600,
                color: isDark ? AuraColors.lightInk : AuraColors.darkInk,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatMNT(price),
                  style: TextStyle(
                    fontSize: wide ? 18 : 14,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AuraColors.lightInk : AuraColors.darkInk,
                  ),
                ),
                if (!available)
                  const Tooltip(
                      message: 'Дууссан',
                      child: Icon(Icons.remove_shopping_cart_outlined))
                else
                  Builder(
                    builder: (btnCtx) => GestureDetector(
                      onTap: () {
                        final box = btnCtx.findRenderObject() as RenderBox?;
                        if (box != null) {
                          final center = box.localToGlobal(
                              Offset(box.size.width / 2, box.size.height / 2));
                          FlyToCartLayer.launch(
                            context: context,
                            startGlobalPos: center,
                            cartTargetKey: ref.read(cartTargetKeyProvider),
                            imageUrl: imgUrl,
                          );
                        }
                        ref.read(cartProvider.notifier).addProduct(product);
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? AuraColors.amberGold
                              : AuraColors.darkInk,
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: isDark
                              ? AuraColors.darkCanvas
                              : AuraColors.lightInk,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const _hoverDur = Duration(milliseconds: 260);

/// Desktop/web: card grows and lifts while the cursor is over it.
/// Touch: card dips slightly while pressed.
class _HoverZoom extends StatefulWidget {
  const _HoverZoom({required this.builder, this.onTap});
  final Widget Function(bool hovered) builder;
  final VoidCallback? onTap;

  @override
  State<_HoverZoom> createState() => _HoverZoomState();
}

class _HoverZoomState extends State<_HoverZoom> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.97 : (_hovered ? 1.04 : 1.0);
    return MouseRegion(
      cursor:
          widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedSlide(
          offset: Offset(0, _hovered && !_pressed ? -0.015 : 0),
          duration: _hoverDur,
          curve: Curves.easeOutCubic,
          child: AnimatedScale(
            scale: scale,
            duration: _pressed ? const Duration(milliseconds: 110) : _hoverDur,
            curve: Curves.easeOutCubic,
            child: widget.builder(_hovered),
          ),
        ),
      ),
    );
  }
}
