import 'package:flutter/material.dart';
import '../state/aura_providers.dart';

/// Smoothly counts up/down whenever the MNT price changes (e.g. adding shots, milk, size, or qty).
class AnimatedPriceText extends StatelessWidget {
  final int amount;
  final TextStyle? style;
  final Duration duration;

  const AnimatedPriceText({
    super.key,
    required this.amount,
    this.style,
    this.duration = const Duration(milliseconds: 340),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, value, __) {
        return Text(
          formatMNT(value.round()),
          style: style,
        );
      },
    );
  }
}
