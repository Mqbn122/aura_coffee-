import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../motion/aura_motion.dart';
import '../theme/aura_theme.dart';

/// Segmented choice whose amber pill slides to the selected option.
class SlidingToggle extends StatelessWidget {
  const SlidingToggle({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// (value, label) pairs.
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final at =
        options.indexWhere((o) => o.$1 == value).clamp(0, options.length - 1);
    final time = AuraMotion.of(context, AuraMotion.springTime);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? AuraColors.darkSurface : AuraColors.lightSurface,
        borderRadius: BorderRadius.circular(999),
        border:
            Border.all(color: AuraColors.caramelAccent.withValues(alpha: 0.18)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: time,
              curve: AuraMotion.enter,
              alignment: Alignment(
                  options.length == 1 ? 0 : at / (options.length - 1) * 2 - 1,
                  0),
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AuraColors.amberGold,
                    borderRadius: BorderRadius.all(Radius.circular(999)),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (int i = 0; i < options.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == at,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i == at) return;
                        HapticFeedback.selectionClick();
                        onChanged(options[i].$1);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: AnimatedDefaultTextStyle(
                          duration: AuraMotion.of(context, AuraMotion.quick),
                          textAlign: TextAlign.center,
                          style: DefaultTextStyle.of(context).style.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: i == at ? AuraColors.darkCanvas : ink,
                              ),
                          child: Text(options[i].$2),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
