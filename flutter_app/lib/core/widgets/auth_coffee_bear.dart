import 'package:flutter/material.dart';

enum BearFocusField { none, name, phone, password, confirm }

/// Interactive Barista Coffee Bear Mascot for Login/Register.
/// - Eyes & head smoothly track typed characters in Name / Phone fields
/// - Both paws smoothly rise to cover eyes when typing Password
/// - Right paw lowers to peek when "Show Password" is toggled ON
/// - Expresses error or happy celebration states
class AuthCoffeeBear extends StatelessWidget {
  final BearFocusField focusedField;
  final int textLength;
  final bool showPassword;
  final bool hasError;
  final bool isSuccess;

  const AuthCoffeeBear({
    super.key,
    required this.focusedField,
    required this.textLength,
    required this.showPassword,
    this.hasError = false,
    this.isSuccess = false,
  });

  String get _caption {
    if (isSuccess) return 'Тавтай морил! Кофе ууцгаая';
    if (hasError) return 'Уучлаарай, дахин шалгаад үзээрэй';
    if (focusedField == BearFocusField.password || focusedField == BearFocusField.confirm) {
      return showPassword
          ? 'Хальт харчихлаа шүү!'
          : 'Харахгүй шүү, нууц үгээ бичээрэй';
    }
    if (focusedField == BearFocusField.name) {
      return 'Таны нэрийг анхааралтай харж байна';
    }
    if (focusedField == BearFocusField.phone) {
      return 'Утасны дугаараа оруулаарай';
    }
    return 'AURA бариста баавгай таныг угтаж байна';
  }

  @override
  Widget build(BuildContext context) {
    final isCovering =
        (focusedField == BearFocusField.password || focusedField == BearFocusField.confirm) &&
            !hasError &&
            !isSuccess;
    final isPeeking = isCovering && showPassword;
    final isTracking =
        (focusedField == BearFocusField.name || focusedField == BearFocusField.phone) &&
            !hasError &&
            !isSuccess;

    final ratio = (textLength.clamp(0, 14)) / 14.0;
    final targetEyeX = isTracking
        ? -5.5 + ratio * 11.0
        : isPeeking
            ? 2.5
            : 0.0;
    final targetEyeY = isTracking ? 4.0 : isPeeking ? 2.5 : 0.0;
    final targetLeftPaw = isCovering ? 1.0 : 0.0;
    final targetRightPaw = isCovering ? (isPeeking ? 0.35 : 1.0) : 0.0;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: targetEyeX),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (_, eyeX, __) {
            return TweenAnimationBuilder<double>(
              tween: Tween(end: targetLeftPaw),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              builder: (_, leftPaw, __) {
                return TweenAnimationBuilder<double>(
                  tween: Tween(end: targetRightPaw),
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutBack,
                  builder: (_, rightPaw, __) {
                    return SizedBox(
                      width: 156,
                      height: 132,
                      child: CustomPaint(
                        painter: _CoffeeBearPainter(
                          eyeX: eyeX,
                          eyeY: targetEyeY,
                          leftPawProgress: leftPaw,
                          rightPawProgress: rightPaw,
                          hasError: hasError,
                          isSuccess: isSuccess,
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Text(
            _caption,
            key: ValueKey(_caption),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: hasError
                  ? const Color(0xFFF87171)
                  : isDark
                      ? const Color(0xFFE4B278)
                      : const Color(0xFFB96D2C),
            ),
          ),
        ),
      ],
    );
  }
}

class _CoffeeBearPainter extends CustomPainter {
  final double eyeX;
  final double eyeY;
  final double leftPawProgress;
  final double rightPawProgress;
  final bool hasError;
  final bool isSuccess;

  _CoffeeBearPainter({
    required this.eyeX,
    required this.eyeY,
    required this.leftPawProgress,
    required this.rightPawProgress,
    required this.hasError,
    required this.isSuccess,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    const furDark = Color(0xFF6B3F24);
    const furMain = Color(0xFF8C5634);
    const muzzleCol = Color(0xFFE8C8A9);
    const apronCol = Color(0xFF23130B);

    // Subtle circular backdrop halo
    canvas.drawCircle(
      Offset(cx, 66),
      56,
      Paint()..color = const Color(0xFFD89652).withValues(alpha: 0.14),
    );

    // Shoulders & Barista Apron
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, 114), width: 92, height: 38), const Radius.circular(22)),
      Paint()..color = apronCol,
    );
    // Gold apron strap
    canvas.drawLine(
      Offset(cx - 22, 96),
      Offset(cx - 22, 128),
      Paint()..color = const Color(0xFFD89652)..strokeWidth = 2.5,
    );
    canvas.drawLine(
      Offset(cx + 22, 96),
      Offset(cx + 22, 128),
      Paint()..color = const Color(0xFFD89652)..strokeWidth = 2.5,
    );

    // Ears
    for (final side in [-1.0, 1.0]) {
      final earCenter = Offset(cx + side * 34, 28);
      canvas.drawCircle(earCenter, 15, Paint()..color = furDark);
      canvas.drawCircle(earCenter, 8, Paint()..color = muzzleCol);
    }

    // Head
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, 58), width: 88, height: 76),
      Paint()..color = furMain,
    );

    // Muzzle
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, 72), width: 42, height: 28),
      Paint()..color = muzzleCol,
    );

    // Nose
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, 65), width: 13, height: 9),
      Paint()..color = const Color(0xFF2B150A),
    );

    // Mouth (happy / neutral / worried)
    final mouthPaint = Paint()
      ..color = const Color(0xFF2B150A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final mouthPath = Path();
    if (hasError) {
      mouthPath
        ..moveTo(cx - 8, 79)
        ..quadraticBezierTo(cx, 74, cx + 8, 79);
    } else if (isSuccess) {
      mouthPath
        ..moveTo(cx - 10, 74)
        ..quadraticBezierTo(cx, 85, cx + 10, 74);
    } else {
      mouthPath
        ..moveTo(cx - 8, 75)
        ..quadraticBezierTo(cx, 81, cx + 8, 75);
    }
    canvas.drawPath(mouthPath, mouthPaint);

    // Eyes (with gaze tracking)
    for (final side in [-1.0, 1.0]) {
      final ex = cx + side * 17;
      const ey = 51.0;
      canvas.drawCircle(Offset(ex, ey), 7.5, Paint()..color = Colors.white);
      canvas.drawCircle(
        Offset(ex + eyeX * 0.45, ey + eyeY * 0.45),
        4.2,
        Paint()..color = const Color(0xFF1B0F0A),
      );
      canvas.drawCircle(
        Offset(ex + eyeX * 0.45 - 1.4, ey + eyeY * 0.45 - 1.4),
        1.4,
        Paint()..color = Colors.white,
      );
    }

    // Cheek blush
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + side * 27, 65), width: 12, height: 7),
        Paint()..color = const Color(0xFFE88D67).withValues(alpha: 0.35),
      );
    }

    // Mini Coffee Cup on Apron
    final cupRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, 114), width: 22, height: 22),
      const Radius.circular(5),
    );
    canvas.drawRRect(cupRect, Paint()..color = const Color(0xFFD89652));

    // Animated Left & Right Paws (slide up to cover eyes during password entry)
    void drawPaw(double side, double progress) {
      final restPos = Offset(cx + side * 34, 108);
      final coverPos = Offset(cx + side * 17, 51);
      final pos = Offset.lerp(restPos, coverPos, progress)!;
      canvas.drawOval(
        Rect.fromCenter(center: pos, width: 24, height: 28),
        Paint()..color = furDark,
      );
      canvas.drawOval(
        Rect.fromCenter(center: pos + const Offset(0, 3), width: 12, height: 11),
        Paint()..color = muzzleCol.withValues(alpha: 0.85),
      );
    }

    drawPaw(-1.0, leftPawProgress);
    drawPaw(1.0, rightPawProgress);
  }

  @override
  bool shouldRepaint(covariant _CoffeeBearPainter oldDelegate) => true;
}
