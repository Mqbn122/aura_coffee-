import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/aura_theme.dart';

class AuraFloatingNav extends StatelessWidget {
  final bool member;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AuraFloatingNav({
    super.key,
    this.member = false,
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    (Icons.home_rounded, 'Нүүр'),
    (Icons.coffee_rounded, 'Цэс'),
    (Icons.receipt_long_rounded, 'Захиалга'),
    (Icons.person_rounded, 'Профайл'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1C100A).withValues(alpha: 0.96)
              : AuraColors.lightSurface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(member ? 18 : 999),
          border: Border.all(
            color: isDark
                ? AuraColors.caramelAccent.withValues(alpha: 0.2)
                : AuraColors.darkInk.withValues(alpha: 0.1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: member ? _memberRow(context) : _pillRow(context, isDark),
      ),
    );
  }

  void _tap(int i) {
    if (i == currentIndex) return;
    HapticFeedback.selectionClick();
    onTap(i);
  }

  Widget _memberRow(BuildContext context) {
    return Row(
      children: [
        for (int i = 0; i < _items.length; i++)
          Expanded(
            child: Tooltip(
              message: _items[i].$2,
              child: IconButton(
                isSelected: currentIndex == i,
                onPressed: () => _tap(i),
                icon: AnimatedSlide(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  offset: currentIndex == i ? const Offset(0, -.22) : Offset.zero,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: currentIndex == i ? AuraColors.amberGold : Colors.transparent,
                    ),
                    child: Icon(
                      const [Icons.home_outlined, Icons.coffee_outlined, Icons.receipt_long_outlined, Icons.person_outline][i],
                      size: 21,
                      color: currentIndex == i ? AuraColors.darkInk : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _pillRow(BuildContext context, bool isDark) {
    final n = _items.length;
    final activeIcon = isDark ? AuraColors.amberGold : AuraColors.warmRoast;
    final activeText = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final idle = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    return SizedBox(
      height: 52,
      child: Stack(
        children: [
          // One indicator that glides between tabs.
          AnimatedAlign(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment(n == 1 ? 0 : -1 + 2 * currentIndex / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AuraColors.amberGold.withValues(alpha: isDark ? 0.18 : 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (int i = 0; i < n; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => _tap(i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedScale(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          scale: currentIndex == i ? 1.12 : 1,
                          child: Icon(_items[i].$1, size: 20, color: currentIndex == i ? activeIcon : idle),
                        ),
                        const SizedBox(height: 3),
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: currentIndex == i ? FontWeight.w800 : FontWeight.w600,
                            color: currentIndex == i ? activeText : idle,
                          ),
                          child: Text(_items[i].$2),
                        ),
                      ],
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
