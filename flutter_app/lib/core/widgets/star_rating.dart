import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../motion/aura_motion.dart';
import '../theme/aura_theme.dart';

/// Read-only stars; fractions are drawn exactly (4.3 fills 30% of the last).
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.value, this.size = 16});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, Color color) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < 5; i++) Icon(icon, size: size, color: color),
          ],
        );
    final off = AuraColors.amberGold.withValues(alpha: 0.28);
    return Semantics(
      label: '5-аас ${value.toStringAsFixed(1)} од',
      excludeSemantics: true,
      child: Stack(
        children: [
          row(Icons.star_rounded, off),
          ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: (value / 5).clamp(0.0, 1.0),
              child: row(Icons.star_rounded, AuraColors.amberGold),
            ),
          ),
        ],
      ),
    );
  }
}

/// Five tappable stars that spring as they light up.
class StarPicker extends StatefulWidget {
  const StarPicker({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int>? onChanged;

  @override
  State<StarPicker> createState() => _StarPickerState();
}

class _StarPickerState extends State<StarPicker> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final shown = _hover ?? widget.value;
    final enabled = widget.onChanged != null;
    return MouseRegion(
      onExit: (_) => setState(() => _hover = null),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 1; i <= 5; i++)
            Semantics(
              button: true,
              selected: i == widget.value,
              label: '$i од',
              child: MouseRegion(
                cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
                onEnter: enabled ? (_) => setState(() => _hover = i) : null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: enabled
                      ? () {
                          HapticFeedback.selectionClick();
                          setState(() => _hover = null);
                          widget.onChanged!(i);
                        }
                      : null,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                    child: AnimatedScale(
                      scale: i <= shown ? 1 : 0.86,
                      duration: AuraMotion.of(context, AuraMotion.springTime),
                      curve: AuraMotion.spring,
                      child: Icon(
                        i <= shown
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        key: ValueKey('star-$i'),
                        size: 38,
                        color: i <= shown
                            ? AuraColors.amberGold
                            : AuraColors.amberGold.withValues(alpha: 0.45),
                      ),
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
