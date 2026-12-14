import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../motion/aura_motion.dart';
import '../state/aura_providers.dart';
import '../theme/aura_theme.dart';
import 'animated_price_text.dart';
import 'aura_background.dart';
import 'coffee_pour_cup.dart';
import 'fly_to_cart_layer.dart';
import 'product_hero_image.dart';
import 'product_reviews.dart';
import 'star_rating.dart';

/// Opens the product as a page: the tapped photo grows into its header.
void showProductDetailSheet(
    BuildContext context, Map<String, dynamic> product) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      // Lets Esc close the page on desktop and web.
      barrierDismissible: true,
      transitionDuration: AuraMotion.of(context, AuraMotion.page),
      reverseTransitionDuration: AuraMotion.of(context, AuraMotion.pageBack),
      pageBuilder: (_, __, ___) => _ProductDetailSheet(product: product),
    ),
  );
}

class _ProductDetailSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> product;

  const _ProductDetailSheet({required this.product});

  @override
  ConsumerState<_ProductDetailSheet> createState() =>
      _ProductDetailSheetState();
}

class _ProductDetailSheetState extends ConsumerState<_ProductDetailSheet> {
  // Fixed while the page is open, so a refresh cannot shift the selection.
  late final DrinkOptions _options =
      DrinkOptions.fromDashboard(ref.read(dashboardHomeProvider).valueOrNull);
  List<DrinkOption> get _milks => _options.milks;
  List<DrinkOption> get _syrups => _options.syrups;
  List<DrinkOption> get _packaging => _options.packaging;

  int _variantIdx = 0;
  String _temp = 'Халуун';
  int _milkIdx = 0;
  int _syrupIdx = 0;
  int _packagingIdx = 0;
  int _extraShots = 0;
  int _qty = 1;
  int _pourTrigger = 0;

  List<Map<String, dynamic>> get _variants {
    final raw = (widget.product['variants'] as List?) ?? [];
    if (raw.isEmpty) {
      return [
        {
          'id': widget.product['id'] ?? 1,
          'size_or_weight': 'Дунд (350мл)',
          'price': widget.product['base_price'] ?? 8500,
        }
      ];
    }
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  bool get _isBean => widget.product['product_type'] == 'bean';

  double get _cupScale {
    final label =
        _variants[_variantIdx]['size_or_weight'].toString().toLowerCase();
    if (label.contains('жижиг') || label.contains('250')) return 0.88;
    if (label.contains('том') || label.contains('450')) return 1.12;
    return 1.0;
  }

  int get _unitPrice {
    final base = (_variants[_variantIdx]['price'] as num?)?.toInt() ?? 0;
    if (_isBean) return base;
    return base +
        _milks[_milkIdx].$2 +
        _syrups[_syrupIdx].$2 +
        _extraShots * kExtraShotPriceMnt +
        _packaging[_packagingIdx].$2;
  }

  @override
  void initState() {
    super.initState();
    if (widget.product['temperature_option'] == 'iced') {
      _temp = 'Хүйтэн';
    }
  }

  final _scroll = ScrollController();

  /// Separate, so the phone header never reads the wide list's position.
  final _wideScroll = ScrollController();
  ModalRoute<dynamic>? _modal;
  Animation<double>? _route;
  bool _arrived = false;
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _modal = ModalRoute.of(context);
    final route = _modal?.animation;
    if (route == _route) return;
    _route?.removeStatusListener(_onRoute);
    _route = route?..addStatusListener(_onRoute);
    _arrived =
        route == null || (route.isCompleted && !(_modal?.offstage ?? false));
  }

  // The cup only starts pouring once the photo has landed. While offstage the
  // route pretends to be complete so heroes can be measured; ignore that.
  void _onRoute(AnimationStatus status) {
    if (_modal?.offstage ?? false) return;
    if (status == AnimationStatus.completed && mounted && !_arrived) {
      setState(() => _arrived = true);
    }
  }

  @override
  void dispose() {
    _route?.removeStatusListener(_onRoute);
    _scroll.dispose();
    _wideScroll.dispose();
    super.dispose();
  }

  /// Both layouts briefly share the controller while the window is resized.
  double get _offset => _scroll.positions.length == 1 ? _scroll.offset : 0.0;

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.pop(context);
  }

  String get _imageUrl =>
      widget.product['image_url']?.toString() ?? 'assets/images/latte_art.jpg';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AuraColors.darkCanvas : AuraColors.lightCanvas;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900;
    // Comfortable reading column inside the right half.
    final side = math.max(36.0, (size.width / 2 - 640) / 2);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity:
                  CurveTween(curve: const Interval(0, 0.55)).animate(route),
              child: wide
                  ? AuraBackground(
                      shift: 2.5,
                      // Calmer here: there is a lot of small text.
                      child: ColoredBox(color: bg.withValues(alpha: 0.5)),
                    )
                  : ColoredBox(color: bg),
            ),
          ),
          Positioned.fill(
            // Keeps the review field above the on-screen keyboard.
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: wide
                  ? Row(
                      children: [
                        Expanded(child: SizedBox.expand(child: _photo())),
                        Expanded(
                          child: Column(
                            children: [
                              Expanded(
                                child: ListView(
                                  controller: _wideScroll,
                                  padding:
                                      EdgeInsets.fromLTRB(side, 72, side, 32),
                                  children: _content(isDark, ink),
                                ),
                              ),
                              _bar(isDark, ink, route, side: side),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: _narrow(bg, isDark, ink, route)),
                        _bar(isDark, ink, route),
                      ],
                    ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 10,
            right: 16,
            child: FadeTransition(
              opacity: CurveTween(curve: const Interval(0.4, 1)).animate(route),
              child: IconButton(
                tooltip: 'Хаах',
                onPressed: _close,
                style: IconButton.styleFrom(
                  backgroundColor:
                      const Color(0xFF140B07).withValues(alpha: 0.72),
                  side: BorderSide(
                      color: AuraColors.caramelAccent.withValues(alpha: 0.3)),
                ),
                icon:
                    const Icon(Icons.close_rounded, color: AuraColors.lightInk),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _photo() =>
      ProductHeroImage(product: widget.product, url: _imageUrl, cardRadius: 0);

  /// Phone layout: the photo sits behind, drifts at half speed and stretches
  /// on pull; the rounded sheet scrolls over it and the name pins on top.
  Widget _narrow(Color bg, bool isDark, Color ink, Animation<double> route) {
    return LayoutBuilder(
      builder: (context, box) {
        final top = MediaQuery.paddingOf(context).top;
        // From the screen, not the box: the keyboard must not shrink it.
        final photoH = ((MediaQuery.sizeOf(context).height - 90) * 0.46)
            .clamp(220.0, 400.0);
        final still = AuraMotion.reduced(context);
        return Stack(
          children: [
            AnimatedBuilder(
              animation: _scroll,
              child: _photo(),
              builder: (_, photo) {
                final o = _offset;
                return Positioned(
                  top: still ? -o.clamp(0.0, photoH) : (o > 0 ? -o * 0.5 : 0),
                  left: 0,
                  right: 0,
                  height: photoH + (o < 0 ? -o : 0),
                  child: photo!,
                );
              },
            ),
            NotificationListener<ScrollUpdateNotification>(
              // Pulling well past the top closes the page, like the old sheet.
              onNotification: (n) {
                if (n.depth == 0 &&
                    n.dragDetails != null &&
                    n.metrics.pixels < -96) {
                  _close();
                }
                return false;
              },
              child: SingleChildScrollView(
                controller: _scroll,
                physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics()),
                child: Padding(
                  padding: EdgeInsets.only(top: photoH - 30),
                  child: SlideTransition(
                    position:
                        Tween(begin: const Offset(0, 0.35), end: Offset.zero)
                            .animate(CurvedAnimation(
                                parent: route,
                                curve: AuraMotion.enter,
                                reverseCurve: Curves.easeInCubic)),
                    child: FadeTransition(
                      opacity: CurveTween(curve: const Interval(0.1, 0.6))
                          .animate(route),
                      child: Container(
                        width: double.infinity,
                        constraints: BoxConstraints(
                            minHeight: box.maxHeight - photoH + 30),
                        padding: const EdgeInsets.fromLTRB(20, 26, 20, 28),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(32)),
                          border: Border(
                            top: BorderSide(
                                color: AuraColors.caramelAccent
                                    .withValues(alpha: 0.2)),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: _content(isDark, ink),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _scroll,
              builder: (_, child) {
                final o = _offset;
                final t = ((o - (photoH - top - 110)) / 70).clamp(0.0, 1.0);
                return IgnorePointer(
                  child: Opacity(
                    opacity: t,
                    child: Transform.translate(
                        offset: Offset(0, (1 - t) * -10), child: child),
                  ),
                );
              },
              child: Container(
                padding: EdgeInsets.fromLTRB(20, top + 22, 76, 22),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: bg.withValues(alpha: 0.97),
                  border: Border(
                    bottom: BorderSide(
                        color:
                            AuraColors.caramelAccent.withValues(alpha: 0.16)),
                  ),
                ),
                child: ExcludeSemantics(
                  child: Text(
                    widget.product['name']?.toString() ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.playfairDisplay(
                        fontSize: 18, fontWeight: FontWeight.w600, color: ink),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _content(bool isDark, Color ink) {
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final items = <Widget>[
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.product['brand'] ?? 'AURA'} · ${widget.product['origin_country'] ?? ''}',
            style: TextStyle(
                fontSize: 12, color: muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            widget.product['name']?.toString() ?? '',
            style: GoogleFonts.playfairDisplay(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.product['flavor_notes']?.toString() ?? '',
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          const SizedBox(height: 8),
          _stars(muted),
        ],
      ),
      const SizedBox(height: 16),
      // Live Pouring Coffee Cup Visualizer (for drinks)
      if (!_isBean)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AuraColors.caramelAccent.withValues(alpha: 0.18),
            ),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 168,
                child: _arrived
                    ? CoffeePourCup(
                        temperature: _temp,
                        milkName: _milks[_milkIdx].$1,
                        syrupName: _syrups[_syrupIdx].$1,
                        extraShots: _extraShots,
                        cupScale: _cupScale,
                        pourTrigger: _pourTrigger,
                      )
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                '$_temp · ${_milks[_milkIdx].$1}${_extraShots > 0 ? ' · +$_extraShots шот' : ''}',
                style: TextStyle(
                    fontSize: 11.5, color: muted, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),

      const SizedBox(height: 18),

      // Size / Weight
      _SectionLabel('Хэмжээ / Жин', ink),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (int i = 0; i < _variants.length; i++)
            _OptionPill(
              label:
                  '${_variants[i]['size_or_weight']} (${formatMNT(_variants[i]['price'] as num)})',
              selected: _variantIdx == i,
              onTap: () => setState(() {
                _variantIdx = i;
                _pourTrigger++;
              }),
            ),
        ],
      ),

      if (!_isBean) ...[
        const SizedBox(height: 18),
        _SectionLabel('Температур', ink),
        const SizedBox(height: 8),
        Row(
          children: ['Халуун', 'Хүйтэн'].map((t) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _OptionPill(
                label: t,
                selected: _temp == t,
                onTap: () => setState(() {
                  _temp = t;
                  _pourTrigger++;
                }),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        _SectionLabel('Сүүний сонголт', ink),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (int i = 0; i < _milks.length; i++)
              _OptionPill(
                label: _milks[i].$2 > 0
                    ? '${_milks[i].$1} (+${formatMNT(_milks[i].$2)})'
                    : _milks[i].$1,
                selected: _milkIdx == i,
                onTap: () => setState(() {
                  _milkIdx = i;
                  _pourTrigger++;
                }),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _SectionLabel('Нэмэлт Espresso шот (+1,500₮)', ink),
            Row(
              children: [
                _RoundQtyBtn(
                  icon: Icons.remove_rounded,
                  onTap: _extraShots > 0
                      ? () => setState(() {
                            _extraShots--;
                            _pourTrigger++;
                          })
                      : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('$_extraShots',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: ink)),
                ),
                _RoundQtyBtn(
                  icon: Icons.add_rounded,
                  onTap: _extraShots < 3
                      ? () => setState(() {
                            _extraShots++;
                            _pourTrigger++;
                          })
                      : null,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionLabel('Сироп', ink),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (int i = 0; i < _syrups.length; i++)
              _OptionPill(
                label: _syrups[i].$2 > 0
                    ? '${_syrups[i].$1} (+${formatMNT(_syrups[i].$2)})'
                    : _syrups[i].$1,
                selected: _syrupIdx == i,
                onTap: () => setState(() {
                  _syrupIdx = i;
                  _pourTrigger++;
                }),
              ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionLabel('Авч явах савлагаа', ink),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (int i = 0; i < _packaging.length; i++)
              _OptionPill(
                label: _packaging[i].$2 > 0
                    ? '${_packaging[i].$1} (+${formatMNT(_packaging[i].$2)})'
                    : _packaging[i].$1,
                selected: _packagingIdx == i,
                onTap: () => setState(() => _packagingIdx = i),
              ),
          ],
        ),
      ],
      if (_productId != null)
        ProductReviews(
          key: const ValueKey('reviews'),
          productId: _productId!,
          onSignIn: () {
            ref.read(navIndexProvider.notifier).state = 3;
            _close();
          },
        ),
    ];
    return [
      for (int i = 0; i < items.length; i++)
        RouteStagger(index: i ~/ 3, child: items[i]),
    ];
  }

  int? get _productId => (widget.product['id'] as num?)?.toInt();

  /// Live average under the name, from the same source as the review section.
  Widget _stars(Color muted) {
    final id = _productId;
    final live =
        id == null ? null : ref.watch(reviewSummaryProvider(id)).valueOrNull;
    final count =
        (live?['count'] as num?)?.toInt() ?? reviewCount(widget.product);
    final average =
        ((live == null ? widget.product['rating'] : live['average']) as num?)
            ?.toDouble();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StarRow(value: count == 0 ? 0 : average ?? 0, size: 18),
        const SizedBox(width: 8),
        Text(
          count == 0 || average == null
              ? 'Сэтгэгдэл хараахан алга'
              : '${average.toStringAsFixed(1)} · $count сэтгэгдэл',
          style: TextStyle(
              fontSize: 12.5, color: muted, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _bar(bool isDark, Color ink, Animation<double> route,
      {double side = 20}) {
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;
    return SlideTransition(
      position: Tween(begin: const Offset(0, 1.1), end: Offset.zero).animate(
          CurvedAnimation(
              parent: route,
              curve: const Interval(0.3, 1, curve: AuraMotion.enter),
              reverseCurve: Curves.easeInCubic)),
      child: Container(
        padding: EdgeInsets.fromLTRB(
            side, 12, side, 14 + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(
          color: surface,
          border: Border(
              top: BorderSide(
                  color: AuraColors.caramelAccent.withValues(alpha: 0.16))),
        ),
        child: Row(
          children: [
            Row(
              children: [
                _RoundQtyBtn(
                  icon: Icons.remove_rounded,
                  onTap: _qty > 1 ? () => setState(() => _qty--) : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('$_qty',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: ink)),
                ),
                _RoundQtyBtn(
                  icon: Icons.add_rounded,
                  onTap: () => setState(() => _qty++),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Builder(
                builder: (btnCtx) => ElevatedButton(
                  onPressed: () {
                    if (_closing) return;
                    final variant = _variants[_variantIdx];
                    final summary = _isBean
                        ? variant['size_or_weight'].toString()
                        : [
                            _temp,
                            _milks[_milkIdx].$1,
                            if (_extraShots > 0) '+$_extraShots шот',
                            if (_syrupIdx > 0) _syrups[_syrupIdx].$1,
                            if (_packagingIdx > 0) _packaging[_packagingIdx].$1,
                          ].join(' · ');

                    final box = btnCtx.findRenderObject() as RenderBox?;
                    if (box != null) {
                      final pos = box.localToGlobal(
                          Offset(box.size.width / 2, box.size.height / 2));
                      FlyToCartLayer.launch(
                        context: context,
                        startGlobalPos: pos,
                        cartTargetKey: ref.read(cartTargetKeyProvider),
                        imageUrl: _imageUrl,
                      );
                    }

                    ref.read(cartProvider.notifier).addCustomized(
                          product: widget.product,
                          variantId: (variant['id'] as num?)?.toInt() ?? 1,
                          sizeLabel: variant['size_or_weight'].toString(),
                          unitPrice: _unitPrice,
                          quantity: _qty,
                          optionsSummary: summary,
                          // Beans have no drink options.
                          rawOptions: _isBean
                              ? const {}
                              : {
                                  'temperature': _temp,
                                  'milkName': _milks[_milkIdx].$1,
                                  'syrupName': _syrups[_syrupIdx].$1,
                                  'extraShots': _extraShots,
                                  'packagingName': _packaging[_packagingIdx].$1,
                                },
                        );
                    _close();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AuraColors.amberGold,
                    foregroundColor: AuraColors.darkCanvas,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Сагсанд нэмэх · ',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 13.5)),
                        AnimatedPriceText(
                          amount: _unitPrice * _qty,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final Color color;
  const _SectionLabel(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style:
            TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color));
  }
}

class _OptionPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OptionPill(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AuraColors.amberGold
              : (isDark ? AuraColors.darkElevated : AuraColors.lightMuted),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AuraColors.amberGold
                : (isDark
                    ? AuraColors.caramelAccent.withValues(alpha: 0.2)
                    : AuraColors.darkInk.withValues(alpha: 0.1)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected
                ? AuraColors.darkCanvas
                : (isDark ? AuraColors.lightInk : AuraColors.darkInk),
          ),
        ),
      ),
    );
  }
}

class _RoundQtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _RoundQtyBtn({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? AuraColors.darkElevated : AuraColors.lightMuted,
        ),
        child: Icon(
          icon,
          size: 16,
          color: onTap == null
              ? Colors.grey
              : (isDark ? AuraColors.lightInk : AuraColors.darkInk),
        ),
      ),
    );
  }
}
