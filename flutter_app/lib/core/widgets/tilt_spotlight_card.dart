import 'package:flutter/material.dart';

/// 3D Perspective Tilt + Warm Cursor/Touch Spotlight card for the Bento Showcase.
class TiltSpotlightCard extends StatefulWidget {
  final Widget child;
  final double maxTiltRadians;
  final Color spotlightColor;
  final BorderRadius borderRadius;

  const TiltSpotlightCard({
    super.key,
    required this.child,
    this.maxTiltRadians = 0.085,
    this.spotlightColor = const Color(0x3DE4B278),
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
  });

  @override
  State<TiltSpotlightCard> createState() => _TiltSpotlightCardState();
}

class _TiltSpotlightCardState extends State<TiltSpotlightCard> {
  double _rotX = 0;
  double _rotY = 0;
  Alignment _spotAlign = Alignment.center;
  bool _active = false;

  void _updateFromLocal(Offset pos, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final nx = (pos.dx / size.width).clamp(0.0, 1.0);
    final ny = (pos.dy / size.height).clamp(0.0, 1.0);
    setState(() {
      _active = true;
      _rotY = (nx - 0.5) * 2 * widget.maxTiltRadians;
      _rotX = (0.5 - ny) * 2 * widget.maxTiltRadians;
      _spotAlign = Alignment(nx * 2 - 1, ny * 2 - 1);
    });
  }

  void _reset() {
    setState(() {
      _active = false;
      _rotX = 0;
      _rotY = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateX(_rotX)
      ..rotateY(_rotY);

    return LayoutBuilder(
      builder: (context, constraints) {
        return MouseRegion(
          onHover: (e) => _updateFromLocal(e.localPosition, Size(constraints.maxWidth, constraints.maxHeight)),
          onExit: (_) => _reset(),
          child: GestureDetector(
            onPanUpdate: (d) => _updateFromLocal(d.localPosition, Size(constraints.maxWidth, constraints.maxHeight)),
            onPanEnd: (_) => _reset(),
            onPanCancel: _reset,
            child: TweenAnimationBuilder<Matrix4>(
              duration: Duration(milliseconds: _active ? 100 : 380),
              curve: Curves.easeOutCubic,
              tween: Matrix4Tween(begin: matrix, end: matrix),
              builder: (_, value, child) {
                return Transform(
                  alignment: Alignment.center,
                  transform: value,
                  child: child,
                );
              },
              child: ClipRRect(
                borderRadius: widget.borderRadius,
                child: Stack(
                  children: [
                    widget.child,
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 220),
                          opacity: _active ? 1 : 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: _spotAlign,
                                radius: 0.72,
                                colors: [
                                  widget.spotlightColor,
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
