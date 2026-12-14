import 'package:flutter/material.dart';
import '../layout/aura_layout.dart';
import '../motion/aura_motion.dart';
import '../theme/aura_theme.dart';

const auraTabLabels = ['Нүүр', 'Цэс', 'Захиалга', 'Профайл'];

/// Website header for wide windows, aligned with the page content.
class AuraTopNav extends StatelessWidget implements PreferredSizeWidget {
  const AuraTopNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.logo,
    required this.actions,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final Widget logo;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(80);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvas = isDark ? AuraColors.darkCanvas : AuraColors.lightCanvas;
    return Material(
      color: canvas.withValues(alpha: isDark ? 0.42 : 0.5),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AuraLayout.gutter(context)),
          child: SizedBox(
            height: 80,
            child: Row(
              children: [
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: logo),
                ),
                for (int i = 0; i < auraTabLabels.length; i++)
                  _NavLink(
                    label: auraTabLabels[i],
                    active: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: actions,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  const _NavLink({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final accent = isDark ? AuraColors.caramelAccent : AuraColors.warmRoast;
    final time = AuraMotion.of(context, const Duration(milliseconds: 320));
    return Semantics(
      selected: widget.active,
      child: InkWell(
        onTap: widget.onTap,
        onHover: (v) => setState(() => _hover = v),
        borderRadius: BorderRadius.circular(14),
        hoverColor: Colors.transparent,
        splashColor: accent.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AnimatedDefaultTextStyle(
                  duration: time,
                  maxLines: 1,
                  softWrap: false,
                  style: DefaultTextStyle.of(context).style.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: widget.active || _hover
                            ? accent
                            : ink.withValues(alpha: 0.82),
                      ),
                  child: Text(widget.label),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedScale(
                  scale: widget.active ? 1 : (_hover ? 0.45 : 0),
                  duration: time,
                  curve: AuraMotion.enter,
                  child: Container(
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
