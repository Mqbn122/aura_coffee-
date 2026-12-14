import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../theme/aura_theme.dart';

class AuraImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;

  const AuraImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final src = (url ?? '').trim();
    if (src.startsWith('assets/')) {
      // The bundled photos are ~1200px wide; decoding them at the size they
      // are shown keeps the first screen from stalling on big decodes.
      return LayoutBuilder(builder: (context, box) {
        final w = width ?? (box.maxWidth.isFinite ? box.maxWidth : null);
        final h = height ?? (box.maxHeight.isFinite ? box.maxHeight : null);
        // BoxFit.cover in a tall box scales by height, so leave room for the
        // widest bundled photo (~1.8:1) to stay sharp.
        final shown = w == null
            ? null
            : (h == null ? w : (w > h * 1.8 ? w : h * 1.8));
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final decodeWidth =
            shown == null ? null : (shown * dpr).round().clamp(64, 1400);
        return Image.asset(
          src,
          fit: fit,
          width: width,
          height: height,
          cacheWidth: decodeWidth,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _fallback(context),
        );
      });
    }
    if (src.startsWith('http://') || src.startsWith('https://')) {
      // On web, CachedNetworkImage re-requests with If-Modified-Since, gets
      // 304 back and has no stored file to fall back on, so the image breaks
      // after navigating away and back. The browser already caches images,
      // so Image.network is the reliable choice there.
      if (kIsWeb) {
        return Image.network(
          src,
          fit: fit,
          width: width,
          height: height,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _fallback(context),
        );
      }
      return CachedNetworkImage(
        imageUrl: src,
        fit: fit,
        width: width,
        height: height,
        errorWidget: (_, __, ___) => _fallback(context),
      );
    }
    return Image.asset(
      'assets/images/latte_art.jpg',
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => _fallback(context),
    );
  }

  Widget _fallback(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      color: isDark ? const Color(0xFF28221B) : const Color(0xFFE7DFD2),
      child: const Center(
        child: Icon(Icons.coffee_rounded, size: 34, color: AuraColors.caramelAccent),
      ),
    );
  }
}
