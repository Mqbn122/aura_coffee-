import 'package:curved_navigation_bar/curved_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/aura_theme.dart';

/// Bottom navigation built on `curved_navigation_bar`: the active tab rises
/// into a floating amber bubble and the bar bends around it like liquid.
class AuraCurvedNav extends StatelessWidget {
  const AuraCurvedNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.badgeCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Shown on the Orders tab when > 0.
  final int badgeCount;

  static const _tabs = [
    (Icons.home_rounded, 'Нүүр'),
    (Icons.local_cafe_rounded, 'Цэс'),
    (Icons.receipt_long_rounded, 'Захиалга'),
    (Icons.person_rounded, 'Профайл'),
  ];

  static const double _barHeight = 62;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor = isDark ? const Color(0xFF1C100A) : AuraColors.lightSurface;
    final idle = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: DecoratedBox(
          // Soft shadow only under the bar body, so the notch stays clean.
          decoration: BoxDecoration(boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ]),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CurvedNavigationBar(
                index: currentIndex,
                height: _barHeight,
                color: barColor,
                buttonBackgroundColor: AuraColors.amberGold,
                backgroundColor: Colors.transparent,
                animationCurve: Curves.easeOutCubic,
                animationDuration: const Duration(milliseconds: 380),
                onTap: (i) {
                  if (i == currentIndex) return;
                  HapticFeedback.selectionClick();
                  onTap(i);
                },
                items: [
                  for (int i = 0; i < _tabs.length; i++)
                    _NavIcon(
                      icon: _tabs[i].$1,
                      label: _tabs[i].$2,
                      active: i == currentIndex,
                      idle: idle,
                      badge: i == 2 ? badgeCount : 0,
                    ),
                ],
              ),
              // Fill the home-indicator area with the bar colour + active label.
              Container(
                width: double.infinity,
                color: barColor,
                padding: EdgeInsets.only(
                    bottom: bottomInset > 0 ? bottomInset - 6 : 6),
                child: Row(
                  children: [
                    for (int i = 0; i < _tabs.length; i++)
                      Expanded(
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1,
                              fontWeight: i == currentIndex
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: i == currentIndex
                                  ? (isDark
                                      ? AuraColors.amberGold
                                      : AuraColors.warmRoast)
                                  : idle,
                            ),
                            child: Text(_tabs[i].$2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.icon,
    required this.label,
    required this.active,
    required this.idle,
    required this.badge,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color idle;
  final int badge;

  @override
  Widget build(BuildContext context) {
    Widget child = Icon(
      icon,
      size: active ? 26 : 23,
      color: active ? AuraColors.darkCanvas : idle,
      semanticLabel: label,
    );

    if (active) {
      // Little pop when the icon lands in the bubble.
      child = child
          .animate(key: ValueKey('nav-$label'))
          .scaleXY(
              begin: .6, end: 1, duration: 420.ms, curve: Curves.easeOutBack)
          .rotate(
              begin: -.06, end: 0, duration: 420.ms, curve: Curves.easeOutBack);
    }

    if (badge > 0) {
      child = Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned(
            right: -6,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: const Color(0xFFD9645A),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text('$badge',
                  style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ).animate().scale(duration: 300.ms, curve: Curves.easeOutBack),
          ),
        ],
      );
    }
    return child;
  }
}
