import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../motion/aura_motion.dart';
import '../state/aura_providers.dart';
import '../theme/aura_theme.dart';
import 'animated_price_text.dart';
import 'aura_image.dart';
import 'cart_drawer_sheet.dart';

/// Smart Floating Cart Bar showing stacked coffee thumbnails, item count, and rolling total price.
class FloatingCartBar extends ConsumerStatefulWidget {
  const FloatingCartBar({super.key});

  @override
  ConsumerState<FloatingCartBar> createState() => _FloatingCartBarState();
}

class _FloatingCartBarState extends ConsumerState<FloatingCartBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this,
      duration: AuraMotion.springTime,
      reverseDuration: const Duration(milliseconds: 260))
    ..addStatusListener((s) {
      if (s.isDismissed) setState(() {});
    });
  late final Animation<Offset> _slide =
      Tween(begin: const Offset(0, 2.6), end: Offset.zero).animate(
          CurvedAnimation(
              parent: _ctrl,
              curve: AuraMotion.spring,
              reverseCurve: Curves.easeInCubic));

  /// What to keep drawing while the bar slides away from an emptied cart.
  List<CartItemModel> _last = const [];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(cartProvider);
    final still = AuraMotion.reduced(context);
    if (current.isNotEmpty) {
      _last = current;
      if (still) {
        _ctrl.value = 1;
      } else if (!_ctrl.isCompleted &&
          _ctrl.status != AnimationStatus.forward) {
        _ctrl.forward();
      }
    } else if (still) {
      return const SizedBox.shrink();
    } else if (_ctrl.value > 0 && _ctrl.status != AnimationStatus.reverse) {
      _ctrl.reverse();
    }
    if (current.isEmpty && _ctrl.isDismissed) return const SizedBox.shrink();
    final cart = _last;

    final totalCount = cart.fold<int>(0, (sum, i) => sum + i.quantity);
    final totalAmount =
        cart.fold<int>(0, (sum, i) => sum + i.unitPrice * i.quantity);
    final uniqueThumbs = <String>[];
    for (final item in cart) {
      if (!uniqueThumbs.contains(item.imageUrl)) {
        uniqueThumbs.add(item.imageUrl);
      }
    }
    final thumbs = uniqueThumbs.take(3).toList();
    final overflow = uniqueThumbs.length - thumbs.length;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Springs up from behind the nav, then pulses whenever the count changes.
    return SlideTransition(
      position: _slide,
      child: SpringPop(
        trigger: totalCount,
        amount: 0.06,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: PressScale(
              onTap:
                  current.isEmpty ? null : () => showCartDrawerSheet(context),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: (isDark
                                ? const Color(0xFF24140D)
                                : AuraColors.darkInk)
                            .withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color:
                              AuraColors.caramelAccent.withValues(alpha: 0.32),
                        ),
                      ),
                      child: Row(
                        children: [
                          // Stacked circular coffee thumbnails
                          SizedBox(
                            width: 34.0 +
                                (thumbs.length - 1) * 18.0 +
                                (overflow > 0 ? 18.0 : 0.0),
                            height: 34,
                            child: Stack(
                              children: [
                                for (int i = 0; i < thumbs.length; i++)
                                  Positioned(
                                    left: i * 18.0,
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: AuraColors.amberGold,
                                            width: 1.6),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: AuraImage(
                                          url: thumbs[i],
                                          width: 34,
                                          height: 34),
                                    ),
                                  ),
                                if (overflow > 0)
                                  Positioned(
                                    left: thumbs.length * 18.0,
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AuraColors.amberGold,
                                      ),
                                      child: Text(
                                        '+$overflow',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AuraColors.darkCanvas,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$totalCount бүтээгдэхүүн',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AuraColors.caramelAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AnimatedPriceText(
                                  amount: totalAmount,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AuraColors.lightInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: AuraColors.amberGold,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Сагс',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AuraColors.darkCanvas,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(Icons.arrow_forward_rounded,
                                    size: 14, color: AuraColors.darkCanvas),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
