import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Below [wideFrom] the app keeps its phone design; from there it becomes a
/// website: top navigation, sidebars and a centred content column.
abstract final class AuraLayout {
  static const double wideFrom = 1000;
  static const double maxContent = 1360;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wideFrom;

  /// Side margin that lines every section up with the header.
  static double gutter(BuildContext context, {double narrow = 16}) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < wideFrom) return narrow;
    return math.max(40, (width - maxContent) / 2);
  }
}
