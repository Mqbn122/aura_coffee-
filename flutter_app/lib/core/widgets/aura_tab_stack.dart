import 'package:flutter/material.dart';
import '../motion/aura_motion.dart';

/// Keeps every visited tab alive (like IndexedStack) so switching never
/// rebuilds a page from scratch. The new page glides in from the side it lives
/// on while the old one drifts away. Hidden pages are offstage with tickers
/// muted, so they cost nothing.
class AuraTabStack extends StatefulWidget {
  const AuraTabStack({
    super.key,
    required this.index,
    required this.builder,
    required this.length,
  });

  final int index;
  final int length;
  final Widget Function(BuildContext context, int index) builder;

  @override
  State<AuraTabStack> createState() => _AuraTabStackState();
}

class _AuraTabStackState extends State<AuraTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  )..addStatusListener((s) {
      if (s.isCompleted && _leaving != null) setState(() => _leaving = null);
    });
  late final Animation<double> _glide =
      CurvedAnimation(parent: _ctrl, curve: AuraMotion.enter);
  late final Animation<double> _fadeIn = CurvedAnimation(
      parent: _ctrl, curve: const Interval(0.1, 0.7, curve: Curves.easeOut));
  late final Animation<double> _fadeOut = Tween(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
          parent: _ctrl, curve: const Interval(0, 0.4, curve: Curves.easeOut)));

  static const _still = AlwaysStoppedAnimation(Offset.zero);
  late final Set<int> _visited = {widget.index};
  int? _leaving;
  double _side = 1;

  @override
  void didUpdateWidget(AuraTabStack old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _visited.add(widget.index);
    if (AuraMotion.reduced(context)) {
      _leaving = null;
      _ctrl.value = 1;
      return;
    }
    _side = widget.index > old.index ? 1 : -1;
    _leaving = old.index;
    _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (int i = 0; i < widget.length; i++)
          if (_visited.contains(i))
            _buildPage(context, i)
          else
            const SizedBox.shrink(),
      ],
    );
  }

  Widget _buildPage(BuildContext context, int i) {
    final active = i == widget.index;
    final leaving = i == _leaving;
    // Tree shape stays identical in every state, so page state is kept.
    return Offstage(
      key: ValueKey('tab-$i'),
      offstage: !active && !leaving,
      child: TickerMode(
        enabled: active,
        child: IgnorePointer(
          ignoring: !active,
          child: FadeTransition(
            opacity: active
                ? _fadeIn
                : (leaving ? _fadeOut : kAlwaysCompleteAnimation),
            child: SlideTransition(
              position: active
                  ? Tween(begin: Offset(0.14 * _side, 0), end: Offset.zero)
                      .animate(_glide)
                  : leaving
                      ? Tween(begin: Offset.zero, end: Offset(-0.06 * _side, 0))
                          .animate(_glide)
                      : _still,
              // Hidden tabs may show the same product; only the visible one
              // may take part in hero flights.
              child: HeroMode(
                enabled: active,
                child: RepaintBoundary(child: widget.builder(context, i)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
