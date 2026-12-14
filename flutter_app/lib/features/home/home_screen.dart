import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import '../../core/layout/aura_layout.dart';
import '../../core/motion/aura_motion.dart';
import '../../core/state/aura_providers.dart';
import '../../core/theme/aura_theme.dart';
import '../../core/widgets/aura_image.dart';
import '../../core/widgets/aura_top_nav.dart';
import '../../core/widgets/coffee_card.dart';
import '../../core/widgets/favorite_heart_button.dart';
import '../../core/widgets/fly_to_cart_layer.dart';
import '../../core/widgets/product_detail_sheet.dart';
import '../../core/widgets/product_hero_image.dart';
import '../../core/widgets/tilt_spotlight_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _quickTab = 'all'; // 'all' | 'hot' | 'iced' | 'bean'

  static const _tabs = [
    ('all', 'Бүгд'),
    ('hot', 'Халуун'),
    ('iced', 'Хүйтэн'),
    ('bean', 'Кофены үр'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(userProfileProvider);
    final orderType = ref.watch(orderTypeProvider);
    final dashAsync = ref.watch(dashboardHomeProvider);

    final greeting =
        getTimeGreetingMn(DateTime.now().hour, user?['full_name']?.toString());
    final dash = dashAsync.valueOrNull;
    if (dash == null) {
      return dashAsync.hasError
          ? const Center(
              child: Text(
                  'Цэс ачаалж чадсангүй. Сервертэй дахин холбогдож байна…'))
          : const _HomeSkeleton();
    }
    final allProducts =
        (dash['featured_products'] as List).cast<Map<String, dynamic>>();

    final filtered = allProducts.where((p) {
      if (_quickTab == 'bean') return p['product_type'] == 'bean';
      if (_quickTab == 'hot') {
        return p['product_type'] == 'drink' &&
            (p['temperature_option'] == 'hot' ||
                p['temperature_option'] == 'both');
      }
      if (_quickTab == 'iced') {
        return p['product_type'] == 'drink' &&
            (p['temperature_option'] == 'iced' ||
                p['temperature_option'] == 'both');
      }
      return true;
    }).toList();

    final spotlight = filtered.isNotEmpty ? filtered.first : null;
    final rest = filtered.length > 1
        ? filtered.skip(1).take(6).toList()
        : <Map<String, dynamic>>[];

    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;

    final mostReviewed = [
      for (final p in (dash['products'] as List? ?? const []))
        if (reviewCount(Map<String, dynamic>.from(p as Map)) > 0)
          Map<String, dynamic>.from(p),
    ]..sort((a, b) {
        final byCount = reviewCount(b).compareTo(reviewCount(a));
        return byCount != 0
            ? byCount
            : ((b['rating'] as num?) ?? 0)
                .compareTo((a['rating'] as num?) ?? 0);
      });

    final wide = AuraLayout.isWide(context);
    final gutter = AuraLayout.gutter(context);
    final screen = MediaQuery.sizeOf(context);
    final titleSize = wide ? (screen.width * 0.043).clamp(52.0, 76.0) : 36.0;
    // Wide: one tall highlight beside a grid that ends in a link to the menu.
    final bento = spotlight != null && screen.width >= 1240 && rest.length >= 4;

    final sectionBg = isDark ? AuraColors.darkBento : AuraColors.lightBento;

    return CustomScrollView(
      slivers: [
        // 1. Full-bleed editorial hero with depth on scroll
        SliverToBoxAdapter(
          child: _ParallaxHero(
            minHeight: wide ? (screen.height * 0.76).clamp(540.0, 780.0) : 480,
            centred: wide,
            child: Padding(
              padding: wide
                  ? EdgeInsets.symmetric(horizontal: gutter, vertical: 56)
                  : const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '$greeting · Specialty Roastery',
                          style: TextStyle(
                            fontSize: wide ? 15 : 12,
                            fontWeight: FontWeight.w600,
                            color: AuraColors.caramelAccent,
                          ),
                        ),
                      ),
                      // The website header has its own search.
                      if (!wide)
                        IconButton(
                          onPressed: () {
                            ref.read(menuPresetFilterProvider.notifier).state =
                                const MenuPresetFilter(focusSearch: true);
                            ref.read(navIndexProvider.notifier).state = 1;
                          },
                          style: IconButton.styleFrom(
                            backgroundColor:
                                const Color(0xFF1F120C).withValues(alpha: 0.8),
                            side: BorderSide(
                                color: AuraColors.caramelAccent
                                    .withValues(alpha: 0.25)),
                          ),
                          icon: const Icon(Icons.search_rounded,
                              size: 18, color: AuraColors.lightInk),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  RevealText(
                    'Удаан хэмнэл,',
                    delay: const Duration(milliseconds: 120),
                    style: GoogleFonts.playfairDisplay(
                      fontSize: titleSize,
                      fontWeight: FontWeight.w600,
                      color: AuraColors.lightInk,
                      height: 1.08,
                    ),
                  ),
                  RevealText(
                    'сэтгэл шингэсэн аяга.',
                    delay: const Duration(milliseconds: 260),
                    style: GoogleFonts.playfairDisplay(
                      fontSize: titleSize,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w500,
                      color: AuraColors.caramelAccent,
                      height: 1.12,
                    ),
                  ),
                  SizedBox(height: wide ? 26 : 12),
                  ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: wide ? 600 : double.infinity),
                      child: Text(
                        'AURA COFFEE нь гарал үүсэл тодорхой Arabica үрээр өдөр бүр шинэхэн хуурч, мэргэжлийн баристагийн ур чадвараар аяга бүрийг бэлтгэнэ.',
                        style: TextStyle(
                          fontSize: wide ? 18 : 13.5,
                          color: AuraColors.lightInk.withValues(alpha: 0.78),
                          height: 1.5,
                        ),
                      )),
                  SizedBox(height: wide ? 34 : 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () =>
                            ref.read(navIndexProvider.notifier).state = 1,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AuraColors.amberGold,
                          foregroundColor: AuraColors.darkCanvas,
                          padding: EdgeInsets.symmetric(
                              horizontal: wide ? 34 : 22,
                              vertical: wide ? 20 : 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999)),
                        ),
                        icon: Text('Цэс үзэх',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: wide ? 16 : null)),
                        label:
                            const Icon(Icons.arrow_forward_rounded, size: 16),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          ref.read(orderTypeProvider.notifier).state =
                              'delivery';
                          ref.read(navIndexProvider.notifier).state = 1;
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AuraColors.lightInk,
                          side: BorderSide(
                              color:
                                  AuraColors.lightInk.withValues(alpha: 0.32)),
                          padding: EdgeInsets.symmetric(
                              horizontal: wide ? 30 : 20,
                              vertical: wide ? 20 : 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999)),
                        ),
                        child: Text('Хүргэлтээр захиалах',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: wide ? 16 : null)),
                      ),
                    ],
                  ),
                  SizedBox(height: wide ? 38 : 22),

                  // Floating Glass Takeaway Vignette Card
                  ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: wide ? 480 : double.infinity),
                      child: GestureDetector(
                        onTap: () =>
                            ref.read(navIndexProvider.notifier).state = 1,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF1D1009).withValues(alpha: 0.82),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                                color: AuraColors.caramelAccent
                                    .withValues(alpha: 0.28)),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: const AuraImage(
                                  url: 'assets/images/aura_takeaway_cup.jpg',
                                  width: 54,
                                  height: 54,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'AURA TAKEAWAY',
                                      style: TextStyle(
                                        fontSize: 10,
                                        letterSpacing: 1.4,
                                        fontWeight: FontWeight.w700,
                                        color: AuraColors.caramelAccent,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Дулаан баригч тусгай аягаар савлагдана',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AuraColors.lightInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.arrow_forward_rounded,
                                  size: 16, color: AuraColors.caramelAccent),
                            ],
                          ),
                        ),
                      )),

                  const SizedBox(height: 18),
                  // Order Type Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF24150E),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                          color:
                              AuraColors.caramelAccent.withValues(alpha: 0.22)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final t in [
                          ('pickup', 'Очиж авах'),
                          ('delivery', 'Хүргэлт')
                        ])
                          GestureDetector(
                            onTap: () => ref
                                .read(orderTypeProvider.notifier)
                                .state = t.$1,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 7),
                              decoration: BoxDecoration(
                                color: orderType == t.$1
                                    ? AuraColors.amberGold
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                t.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: orderType == t.$1
                                      ? AuraColors.darkCanvas
                                      : AuraColors.warmMutedText,
                                ),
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
        ),

        // 2. Featured collection: its title shrinks and pins with the filters
        SliverMainAxisGroup(
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _CollectionHeader(
                background: sectionBg,
                gutter: gutter,
                wide: wide,
                ink: ink,
                accent:
                    isDark ? AuraColors.caramelAccent : AuraColors.warmRoast,
                activeTab: _quickTab,
                onSeeAll: () => ref.read(navIndexProvider.notifier).state = 1,
                pills: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _tabs.map((tab) {
                      final active = _quickTab == tab.$1;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _quickTab = tab.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: EdgeInsets.symmetric(
                                horizontal: wide ? 22 : 16,
                                vertical: wide ? 11 : 8),
                            decoration: BoxDecoration(
                              color: active
                                  ? (isDark
                                      ? AuraColors.amberGold
                                      : AuraColors.darkInk)
                                  : (isDark
                                      ? AuraColors.darkElevated
                                      : const Color(0xFFE8DACC)),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              tab.$2,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: active
                                    ? (isDark
                                        ? AuraColors.darkCanvas
                                        : AuraColors.lightInk)
                                    : muted,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(gutter, 8, gutter, wide ? 48 : 28),
              sliver: SliverMainAxisGroup(
                slivers: [
                  if (bento)
                    SliverToBoxAdapter(
                      key: const ValueKey('bento'),
                      child: _bento(spotlight, rest),
                    ),
                  if (spotlight != null && !bento)
                    SliverToBoxAdapter(
                      key: const ValueKey('spotlight'),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: RevealOnScroll(
                          key: ValueKey('spot-${spotlight['id']}'),
                          child: _spotlightCard(spotlight, wide ? 460 : 360),
                        ),
                      ),
                    ),
                  if (!bento)
                    SliverGrid.builder(
                      key: const ValueKey('rest'),
                      gridDelegate: CoffeeCard.gridFor(context),
                      itemCount: rest.length,
                      itemBuilder: (_, idx) => RevealOnScroll(
                        key: ValueKey('card-${rest[idx]['id']}'),
                        delay: AuraMotion.stagger * (idx % 2),
                        child: CoffeeCard(product: rest[idx]),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),

        // What people talk about most; appears with the first review.
        if (mostReviewed.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, wide ? 16 : 8, gutter, 20),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: wide ? 24 : 14),
                    child: RevealText(
                      'Хамгийн их сэтгэгдэлтэй',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: wide ? 38 : 24,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                ),
                SliverGrid.builder(
                  gridDelegate: CoffeeCard.gridFor(context),
                  itemCount: mostReviewed.length.clamp(0, 4),
                  itemBuilder: (_, idx) => RevealOnScroll(
                    key: ValueKey('loved-${mostReviewed[idx]['id']}'),
                    delay: AuraMotion.stagger * (idx % (wide ? 4 : 2)),
                    // May repeat a product above; one hero per photo.
                    child: HeroMode(
                      enabled: false,
                      child: CoffeeCard(product: mostReviewed[idx]),
                    ),
                  ),
                ),
              ],
            ),
          ),

        // 3. Atmospheric companion banner with the smiling coffee Lottie
        SliverToBoxAdapter(
          child: RevealOnScroll(
            child: Padding(
              padding: EdgeInsets.fromLTRB(gutter, 20, gutter, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: SizedBox(
                  height: wide ? 460 : 320,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ParallaxBox(
                        child: SizedBox.expand(
                          child: Image.asset(
                            'assets/images/elevated_cafe_interior.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                Container(color: const Color(0xFF160C07)),
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              const Color(0xFF140B07).withValues(alpha: 0.94),
                              const Color(0xFF140B07).withValues(alpha: 0.65),
                              const Color(0xFF140B07).withValues(alpha: 0.50),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 82,
                              height: 82,
                              // Gently floats up and down forever.
                              child: Animate(
                                onPlay: (c) => c.repeat(reverse: true),
                                effects: [
                                  MoveEffect(
                                      begin: const Offset(0, -4),
                                      end: const Offset(0, 4),
                                      duration: 1800.ms,
                                      curve: Curves.easeInOut)
                                ],
                                child: Lottie.asset(
                                  'assets/lottie/hot_smiling_coffee.json',
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.coffee_rounded,
                                    size: 46,
                                    color: AuraColors.caramelAccent,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Тансаг амт, тайван орчин',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.playfairDisplay(
                                fontSize: wide ? 48 : 26,
                                fontWeight: FontWeight.w600,
                                color: AuraColors.lightInk,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Балга бүрдээ мэдрэгдэх жинхэнэ specialty кофены соёл — дуртай кофегоо яг одоо захиалаарай.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: wide ? 17 : 12.5,
                                color:
                                    AuraColors.lightInk.withValues(alpha: 0.82),
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: () =>
                                  ref.read(navIndexProvider.notifier).state = 1,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AuraColors.lightInk,
                                foregroundColor: AuraColors.darkCanvas,
                                padding: EdgeInsets.symmetric(
                                    horizontal: wide ? 34 : 22,
                                    vertical: wide ? 19 : 11),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999)),
                              ),
                              icon: const Text('Цэс үзэх',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w800)),
                              label: const Icon(Icons.arrow_forward_rounded,
                                  size: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: wide ? const _Footer() : const SizedBox(height: 140),
        ),
      ],
    );
  }

  Widget _bento(
      Map<String, dynamic> spotlight, List<Map<String, dynamic>> rest) {
    // Fits under the pinned headers on ordinary laptop screens.
    final height =
        (MediaQuery.sizeOf(context).height - 210).clamp(660.0, 788.0);
    const gap = 20.0;
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 9,
            child: RevealOnScroll(
              key: ValueKey('spot-${spotlight['id']}'),
              child: _spotlightCard(spotlight, height),
            ),
          ),
          const SizedBox(width: gap),
          Expanded(
            flex: 16,
            child: GridView(
              padding: EdgeInsets.zero,
              primary: false,
              clipBehavior: Clip.none,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisExtent: (height - gap) / 2,
                mainAxisSpacing: gap,
                crossAxisSpacing: gap,
              ),
              children: [
                for (int i = 0; i < rest.length; i++)
                  RevealOnScroll(
                    key: ValueKey('card-${rest[i]['id']}'),
                    delay: AuraMotion.stagger * (i % 3 + 1),
                    child: CoffeeCard(product: rest[i]),
                  ),
                if (rest.length < 6)
                  RevealOnScroll(
                    key: const ValueKey('see-all'),
                    delay: AuraMotion.stagger * 3,
                    child: _SeeAllCard(
                      onTap: () =>
                          ref.read(navIndexProvider.notifier).state = 1,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _spotlightCard(Map<String, dynamic> spotlight, double height) {
    final wide = AuraLayout.isWide(context);
    return TiltSpotlightCard(
      child: GestureDetector(
        onTap: () => showProductDetailSheet(context, spotlight),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(
            children: [
              Positioned.fill(
                child: ProductHeroImage(
                  product: spotlight,
                  url: spotlight['image_url']?.toString() ??
                      'assets/images/hero_espresso.jpg',
                  cardRadius: 28,
                  child: ParallaxBox(
                    child: SizedBox.expand(
                      child: AuraImage(
                        url: spotlight['image_url']?.toString() ??
                            'assets/images/hero_espresso.jpg',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFF120906).withValues(alpha: 0.25),
                        const Color(0xFF120906).withValues(alpha: 0.55),
                        const Color(0xFF120906).withValues(alpha: 0.96),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(wide ? 28 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF140B07).withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AuraColors.caramelAccent
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.auto_awesome_rounded,
                                  size: 13, color: AuraColors.caramelAccent),
                              SizedBox(width: 6),
                              Text(
                                'Өнөөдрийн шилдэг',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AuraColors.caramelAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FavoriteHeartButton(
                          productId: spotlight['id'] as int,
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${spotlight['brand'] ?? 'AURA'} · ${spotlight['origin_country'] ?? ''} · ★ ${ratingLabel(spotlight)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AuraColors.caramelAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          spotlight['name']?.toString() ?? '',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: wide ? 36 : 26,
                            fontWeight: FontWeight.w600,
                            color: AuraColors.lightInk,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          spotlight['flavor_notes']?.toString() ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: wide ? 15.5 : 12.5,
                            color: AuraColors.lightInk.withValues(alpha: 0.78),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formatMNT((spotlight['base_price'] as num?) ?? 0),
                              style: TextStyle(
                                fontSize: wide ? 26 : 20,
                                fontWeight: FontWeight.w900,
                                color: AuraColors.lightInk,
                              ),
                            ),
                            Builder(
                              builder: (btnCtx) => ElevatedButton.icon(
                                onPressed: () {
                                  final box =
                                      btnCtx.findRenderObject() as RenderBox?;
                                  if (box != null) {
                                    final pos = box.localToGlobal(Offset(
                                        box.size.width / 2,
                                        box.size.height / 2));
                                    FlyToCartLayer.launch(
                                      context: context,
                                      startGlobalPos: pos,
                                      cartTargetKey:
                                          ref.read(cartTargetKeyProvider),
                                      imageUrl:
                                          spotlight['image_url']?.toString() ??
                                              'assets/images/hero_espresso.jpg',
                                    );
                                  }
                                  ref
                                      .read(cartProvider.notifier)
                                      .addProduct(spotlight);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AuraColors.amberGold,
                                  foregroundColor: AuraColors.darkCanvas,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 11),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999)),
                                ),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Сагсанд нэмэх',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800)),
                              ),
                            ),
                          ],
                        ),
                      ],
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

/// Last tile of the wide grid.
class _SeeAllCard extends StatefulWidget {
  const _SeeAllCard({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_SeeAllCard> createState() => _SeeAllCardState();
}

class _SeeAllCardState extends State<_SeeAllCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: PressScale(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AuraMotion.of(context, const Duration(milliseconds: 280)),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: AuraColors.amberGold,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color:
                    AuraColors.amberGold.withValues(alpha: _hover ? 0.4 : 0.0),
                blurRadius: 34,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(Icons.local_cafe_rounded,
                  size: 34, color: AuraColors.darkCanvas),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Бүх цэсийг үзэх',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 28,
                      height: 1.12,
                      fontWeight: FontWeight.w700,
                      color: AuraColors.darkCanvas,
                    ),
                  ),
                  const SizedBox(height: 14),
                  AnimatedSlide(
                    offset: Offset(_hover ? 0.35 : 0, 0),
                    duration: AuraMotion.of(
                        context, const Duration(milliseconds: 320)),
                    curve: AuraMotion.enter,
                    child: const Icon(Icons.arrow_forward_rounded,
                        size: 28, color: AuraColors.darkCanvas),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends ConsumerWidget {
  const _Footer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          AuraLayout.gutter(context), 64, AuraLayout.gutter(context), 110),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'AURA COFFEE',
              style: GoogleFonts.playfairDisplay(
                  fontSize: 20, fontWeight: FontWeight.w700, color: ink),
            ),
          ),
          for (int i = 0; i < auraTabLabels.length; i++)
            TextButton(
              onPressed: () => ref.read(navIndexProvider.notifier).state = i,
              child: Text(auraTabLabels[i],
                  style: TextStyle(color: muted, fontSize: 14)),
            ),
          Expanded(
            child: Text(
              '© ${DateTime.now().year} AURA COFFEE',
              textAlign: TextAlign.right,
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo drifts at half speed and stretches on pull; the copy lifts and fades.
class _ParallaxHero extends StatelessWidget {
  const _ParallaxHero({
    required this.child,
    required this.minHeight,
    required this.centred,
  });

  final double minHeight;
  final bool centred;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final position = Scrollable.of(context).position;
    final still = AuraMotion.reduced(context);
    return ClipRect(
      clipper: const _AllowTopOverflow(),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Stack(
          alignment: centred ? Alignment.centerLeft : Alignment.topLeft,
          children: [
            Positioned.fill(
              child: _HeroEdge(
                  child: AnimatedBuilder(
                animation: position,
                builder: (_, photo) {
                  final o = still ? 0.0 : position.pixels;
                  return Transform.translate(
                    offset: Offset(0, o > 0 ? o * 0.45 : 0),
                    child: Transform.scale(
                      alignment: Alignment.bottomCenter,
                      scale: 1 + (o < 0 ? -o / 420 : 0),
                      child: photo,
                    ),
                  );
                },
                child: DecoratedBox(
                  decoration: const BoxDecoration(color: Color(0xFF120906)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _SlowZoom(
                        child: Image.asset(
                          'assets/images/hero_espresso_splash.jpg',
                          fit: BoxFit.cover,
                          alignment: Alignment.centerRight,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              const Color(0xFF120906).withValues(alpha: 0.96),
                              const Color(0xFF120906).withValues(alpha: 0.72),
                              const Color(0xFF120906).withValues(alpha: 0.25),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )),
            ),
            AnimatedBuilder(
              animation: position,
              builder: (_, copy) {
                final o = still ? 0.0 : position.pixels.clamp(0.0, 480.0);
                return Opacity(
                  // Stay readable while the buttons are still in reach.
                  opacity: (1 - (o - 160) / 280).clamp(0.0, 1.0),
                  child: Transform.translate(
                      offset: Offset(0, o * 0.18), child: copy),
                );
              },
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark: the photo dissolves into the moving backdrop. Light: fading a dark
/// photo into cream looks dirty and hides the copy, so it gets round corners.
class _HeroEdge extends StatelessWidget {
  const _HeroEdge({required this.child});

  final Widget child;

  static Widget _fade(Widget child, Gradient gradient) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: gradient.createShader,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.light) {
      return ClipRRect(clipper: const _RoundBottom(), child: child);
    }
    final faded = _fade(
      child,
      const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.8, 1],
      ),
    );
    return faded;
  }
}

/// Round below, open above so the pulled photo can stretch up.
class _RoundBottom extends CustomClipper<RRect> {
  const _RoundBottom();

  @override
  RRect getClip(Size size) => RRect.fromRectAndCorners(
        Rect.fromLTRB(0, -400, size.width, size.height),
        bottomLeft: const Radius.circular(36),
        bottomRight: const Radius.circular(36),
      );

  @override
  bool shouldReclip(_RoundBottom old) => false;
}

/// Clips everything but the top edge, so the pulled photo can stretch up.
class _AllowTopOverflow extends CustomClipper<Rect> {
  const _AllowTopOverflow();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -400, size.width, size.height);

  @override
  bool shouldReclip(_AllowTopOverflow old) => false;
}

/// Photo settles from slightly enlarged when the screen first appears.
class _SlowZoom extends StatelessWidget {
  const _SlowZoom({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.14, end: 1),
      duration: AuraMotion.of(context, const Duration(milliseconds: 1800)),
      curve: AuraMotion.enter,
      builder: (_, scale, photo) => Transform.scale(scale: scale, child: photo),
      child: ClipRect(child: child),
    );
  }
}

class _CollectionHeader extends SliverPersistentHeaderDelegate {
  _CollectionHeader({
    required this.background,
    required this.gutter,
    required this.wide,
    required this.ink,
    required this.accent,
    required this.activeTab,
    required this.onSeeAll,
    required this.pills,
  });

  final Color background, ink, accent;
  final double gutter;
  final bool wide;
  final String activeTab;
  final VoidCallback onSeeAll;
  final Widget pills;

  @override
  double get maxExtent => wide ? 196 : 152;

  @override
  double get minExtent => wide ? 112 : 104;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: ClipRect(
        child: BackdropFilter(
          enabled: t > 0,
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // Clear at rest so the backdrop shows; frosted once pinned.
              color: background.withValues(alpha: 0.78 * t),
              border: Border(
                bottom: BorderSide(color: accent.withValues(alpha: 0.18 * t)),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: gutter,
                  top: (wide ? 44 : 26) - 12 * t,
                  child: Opacity(
                    opacity: (1 - t * 1.8).clamp(0.0, 1.0),
                    child: Text(
                      'ОНЦЛОХ СОНГОЛТ',
                      style: TextStyle(
                        fontSize: wide ? 13 : 11,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: gutter,
                  top: wide ? 64 - 52 * t : 44 - 34 * t,
                  child: Transform.scale(
                    alignment: Alignment.topLeft,
                    scale: 1 - (wide ? 0.45 : 0.3) * t,
                    child: Text(
                      'Онцлох цуглуулга',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: wide ? 44 : 28,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: gutter - 8,
                  top: wide ? 72 - 66 * t : 40 - 38 * t,
                  child: TextButton(
                    onPressed: onSeeAll,
                    child: Text(
                      'Бүх цэс ›',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, color: accent),
                    ),
                  ),
                ),
                Positioned(left: gutter, right: 0, bottom: 12, child: pills),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_CollectionHeader old) =>
      old.background != background ||
      old.gutter != gutter ||
      old.wide != wide ||
      old.ink != ink ||
      old.accent != accent ||
      old.activeTab != activeTab;
}

/// Shape of the real screen while the first data loads.
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget block(double height, {double? width, double radius = 14}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: AuraShimmer.block(context,
              height: height, width: width, radius: radius),
        );
    return AuraShimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
            vertical: 20, horizontal: AuraLayout.gutter(context, narrow: 20)),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              block(14, width: 150),
              const SizedBox(height: 18),
              block(36, width: 230),
              block(36, width: 290),
              block(48),
              block(46, width: 170, radius: 99),
              const SizedBox(height: 60),
              block(30, width: 210),
              block(360, radius: 28),
            ],
          ),
        ],
      ),
    );
  }
}
