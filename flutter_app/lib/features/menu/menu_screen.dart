import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/layout/aura_layout.dart';
import '../../core/motion/aura_motion.dart';
import '../../core/state/aura_providers.dart';
import '../../core/theme/aura_theme.dart';
import '../../core/widgets/coffee_card.dart';

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  /// Moves the list, scroll position included, between phone and wide layout.
  final _listKey = GlobalKey();
  bool _filtersOpen = false;
  bool _availableOnly = false;
  String _type = '', _country = '', _brand = '', _roast = '', _temperature = '';
  String _sort = 'featured', _rating = '';
  final _minPrice = TextEditingController();
  final _maxPrice = TextEditingController();

  String _selectedCategory = 'all';

  @override
  void dispose() {
    _scroll.dispose();
    _minPrice.dispose();
    _maxPrice.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// The search bar stays pinned, so its results must come into view.
  void _toTop() {
    if (!_scroll.hasClients || _scroll.offset <= 0) return;
    final time = AuraMotion.of(context, const Duration(milliseconds: 420));
    time == Duration.zero
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: time, curve: AuraMotion.enter);
  }

  Widget _filterPanel(List<Map<String, dynamic>> products) {
    Map<String, String> catalogOptions(String key, String all) {
      final values = products
          .map((p) => p[key]?.toString() ?? '')
          .where((v) => v.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      return {'': all, for (final v in values) v: v};
    }

    final dark = Theme.of(context).brightness == Brightness.dark;
    final panel = dark ? const Color(0xff24160f) : const Color(0xfffaf4ea);
    final well = dark ? const Color(0xff160d09) : const Color(0xfffffcf6);
    final line = dark ? const Color(0xff493224) : const Color(0xffddcbb6);
    final muted = dark ? const Color(0xffc4ac98) : const Color(0xff705542);
    final ink = dark ? AuraColors.lightInk : AuraColors.darkInk;
    final label =
        TextStyle(color: muted, fontSize: 13, fontWeight: FontWeight.w600);
    final fieldText =
        TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w500);

    Widget chips(
        String value, Map<String, String> choices, ValueChanged<String> select,
        {bool segmented = false}) {
      final buttons =
          Wrap(spacing: segmented ? 2 : 7, runSpacing: 6, children: [
        for (final option in choices.entries)
          ChoiceChip(
            label: Text(option.value),
            labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: value == option.key ? AuraColors.darkInk : muted),
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            shape: const StadiumBorder(),
            side: BorderSide.none,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: well,
            selectedColor: AuraColors.amberGold,
            selected: value == option.key,
            showCheckmark: false,
            onSelected: (_) => setState(() => select(option.key)),
          ),
      ]);
      return segmented
          ? DecoratedBox(
              decoration: BoxDecoration(
                  color: well, borderRadius: BorderRadius.circular(22)),
              child: Padding(padding: const EdgeInsets.all(4), child: buttons),
            )
          : buttons;
    }

    Widget labeled(String title, Widget child) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: label),
            const SizedBox(height: 8),
            child
          ],
        );

    InputDecoration decoration({String? hint}) {
      final border = OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none);
      return InputDecoration(
        filled: true,
        fillColor: well,
        hintText: hint,
        hintStyle: TextStyle(color: muted),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: AuraColors.amberGold)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        isDense: true,
      );
    }

    Widget dropdown(String title, String value, Map<String, String> options,
            ValueChanged<String> select) =>
        labeled(
            title,
            DropdownButtonFormField<String>(
              initialValue: value,
              key: ValueKey('$title-$value'),
              decoration: decoration(),
              dropdownColor: well,
              borderRadius: BorderRadius.circular(14),
              style: fieldText,
              icon: Icon(Icons.keyboard_arrow_down_rounded,
                  size: 18, color: muted),
              isExpanded: true,
              items: [
                for (final e in options.entries)
                  DropdownMenuItem(
                      value: e.key,
                      child: Text(e.value, overflow: TextOverflow.ellipsis))
              ],
              onChanged: (v) {
                if (v != null) setState(() => select(v));
              },
            ));

    Widget price(String title, String hint, TextEditingController controller) =>
        labeled(
            title,
            TextField(
                controller: controller,
                style: fieldText,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: decoration(hint: hint),
                onChanged: (_) => setState(() {})));

    final facets =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      chips(
          _type,
          const {'': 'Бүх төрөл', 'drink': 'Кофе', 'bean': 'Кофены үр'},
          (v) => _type = v,
          segmented: true),
      Divider(color: line, height: 30),
      labeled(
          'Үрийн гарал үүслийн улс',
          chips(_country, catalogOptions('origin_country', 'Бүх улс'),
              (v) => _country = v)),
      const SizedBox(height: 18),
      labeled(
          'Роастери брэнд',
          chips(
              _brand, catalogOptions('brand', 'Бүх брэнд'), (v) => _brand = v)),
    ]);
    final controls =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (context, box) {
        // One column in the narrow sidebar, or the choices are cut off.
        final columns = box.maxWidth < 270 ||
                (AuraLayout.isWide(context) && box.maxWidth < 320)
            ? 1
            : 2;
        final width = (box.maxWidth - 12 * (columns - 1)) / columns;
        final fields = [
          dropdown(
              'Хууралтын зэрэг',
              _roast,
              const {
                '': 'Бүх хууралт',
                'light': 'Зөөлөн',
                'medium': 'Дунд',
                'dark': 'Гүн'
              },
              (v) => _roast = v),
          dropdown(
              'Температур',
              _temperature,
              const {'': 'Бүгд', 'hot': 'Халуун', 'iced': 'Хүйтэн'},
              (v) => _temperature = v),
          dropdown(
              'Эрэмбэлэлт',
              _sort,
              const {
                'featured': 'Онцлох эхэндээ',
                'asc': 'Хямд эхэндээ',
                'desc': 'Үнэтэй эхэндээ',
                'rating': 'Өндөр үнэлгээ',
                'reviews': 'Олон сэтгэгдэлтэй'
              },
              (v) => _sort = v),
          price('Доод үнэ (₮)', '5000', _minPrice),
          price('Дээд үнэ (₮)', '50000', _maxPrice),
          dropdown(
              'Үнэлгээ',
              _rating,
              const {
                '': 'Бүгд',
                '4': '4 ба дээш',
                '4.5': '4.5 ба дээш',
                '5': '5 од'
              },
              (v) => _rating = v),
        ];
        return Wrap(spacing: 12, runSpacing: 16, children: [
          for (final field in fields) SizedBox(width: width, child: field),
        ]);
      }),
      CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _availableOnly,
          title: const Text('Зөвхөн бэлэн'),
          onChanged: (v) => setState(() => _availableOnly = v ?? false)),
      if (_type.isNotEmpty ||
          _brand.isNotEmpty ||
          _country.isNotEmpty ||
          _roast.isNotEmpty ||
          _temperature.isNotEmpty ||
          _rating.isNotEmpty ||
          _availableOnly ||
          _sort != 'featured' ||
          _minPrice.text.isNotEmpty ||
          _maxPrice.text.isNotEmpty ||
          _selectedCategory != 'all')
        TextButton(
            onPressed: () => setState(() {
                  _type =
                      _country = _brand = _roast = _temperature = _rating = '';
                  _sort = 'featured';
                  _availableOnly = false;
                  _selectedCategory = 'all';
                  _minPrice.clear();
                  _maxPrice.clear();
                }),
            child: const Text('Шүүлтүүр цэвэрлэх')),
    ]);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 760;
      return Container(
        padding: EdgeInsets.all(wide ? 24 : 16),
        decoration: BoxDecoration(
            color: panel,
            border: Border.all(color: line),
            borderRadius: BorderRadius.circular(22)),
        child: Material(
            type: MaterialType.transparency,
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: facets),
                    const SizedBox(width: 28),
                    Expanded(child: controls),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        facets,
                        Divider(color: line, height: 32),
                        controls,
                      ])),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final preset = ref.watch(menuPresetFilterProvider);
    if (preset.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _searchFocus.requestFocus();
        ref.read(menuPresetFilterProvider.notifier).state =
            const MenuPresetFilter();
      });
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;

    final dashAsync = ref.watch(dashboardHomeProvider);
    final dash = dashAsync.valueOrNull;
    if (dash == null) {
      return dashAsync.hasError
          ? const Center(
              child: Text(
                  'Цэс ачаалж чадсангүй. Сервертэй дахин холбогдож байна…'))
          : const _MenuSkeleton();
    }

    final categories = [
      {'slug': 'all', 'name': 'Бүгд'},
      ...((dash['categories'] as List?) ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    ];

    final rawProducts = (dash['products'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final query = _searchCtrl.text.trim().toLowerCase();
    final minPrice = int.tryParse(_minPrice.text);
    final maxPrice = int.tryParse(_maxPrice.text);
    final minRating = double.tryParse(_rating) ?? 0;
    final filtered = rawProducts.where((p) {
      final price = p['base_price'] as num;
      if ((_type.isNotEmpty && p['product_type'] != _type) ||
          (_country.isNotEmpty && p['origin_country'] != _country) ||
          (_brand.isNotEmpty && p['brand'] != _brand) ||
          (_roast.isNotEmpty && p['roast_level'] != _roast) ||
          (_temperature.isNotEmpty &&
              (p['product_type'] != 'drink' ||
                  (p['temperature_option'] != _temperature &&
                      p['temperature_option'] != 'both'))) ||
          (minPrice != null && price < minPrice) ||
          (maxPrice != null && price > maxPrice) ||
          ((p['rating'] as num?) ?? 0) < minRating ||
          (_availableOnly && p['is_available'] != true)) return false;
      if (_selectedCategory != 'all') {
        final slug = p['category_slug']?.toString() ?? '';
        final catName = p['category_name']?.toString().toLowerCase() ?? '';
        if (slug != _selectedCategory && !catName.contains(_selectedCategory)) {
          return false;
        }
      }
      if (query.isNotEmpty) {
        final hay =
            '${p['name']} ${p['brand']} ${p['origin_country']} ${p['flavor_notes']}'
                .toLowerCase();
        return hay.contains(query);
      }
      return true;
    }).toList();
    num sortValue(Map<String, dynamic> p) => switch (_sort) {
          'asc' => p['base_price'] as num,
          'desc' => -(p['base_price'] as num),
          'rating' => -((p['rating'] as num?) ?? 0),
          'reviews' => -reviewCount(p),
          _ => p['is_featured'] == true ? 0 : 1,
        };
    filtered.sort((a, b) {
      final order = sortValue(a).compareTo(sortValue(b));
      return order != 0 ? order : (a['id'] as int).compareTo(b['id'] as int);
    });

    final canvas = isDark ? AuraColors.darkCanvas : AuraColors.lightCanvas;
    final idToIndex = {
      for (int i = 0; i < filtered.length; i++) filtered[i]['id']: i
    };

    final wide = AuraLayout.isWide(context);
    final title = <Widget>[
      Text(
        'AURA COFFEE · БҮРЭН ЦЭС',
        style: TextStyle(
          fontSize: wide ? 12.5 : 11,
          letterSpacing: 1.5,
          fontWeight: FontWeight.w700,
          color: isDark ? AuraColors.caramelAccent : AuraColors.warmRoast,
        ),
      ),
      SizedBox(height: wide ? 10 : 4),
      RevealText(
        'Кофе цэс & Үр',
        style: GoogleFonts.playfairDisplay(
          fontSize: wide ? 42 : 28,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
    ];
    final Widget count = AnimatedSwitcher(
      duration: AuraMotion.of(context, AuraMotion.quick),
      child: Text(
        'Нийт ${filtered.length} бүтээгдэхүүн',
        key: ValueKey(filtered.length),
        style: TextStyle(
            fontSize: wide ? 15 : 12,
            color: muted,
            fontWeight: FontWeight.w600),
      ),
    );
    // Room for a hovered card's glow at the edges.
    final side = wide ? 8.0 : 16.0;

    final categoryChips = categories.map<Widget>((cat) {
      final slug = cat['slug']?.toString() ?? 'all';
      final active = _selectedCategory == slug;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: PressScale(
          onTap: () {
            if (active) return;
            HapticFeedback.selectionClick();
            setState(() => _selectedCategory = slug);
            _toTop();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(
                horizontal: wide ? 19 : 15, vertical: wide ? 11 : 8),
            decoration: BoxDecoration(
              color: active
                  ? (isDark ? AuraColors.amberGold : AuraColors.darkInk)
                  : (isDark ? AuraColors.darkSurface : AuraColors.lightSurface),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: active
                    ? Colors.transparent
                    : (isDark
                        ? AuraColors.caramelAccent.withValues(alpha: 0.16)
                        : AuraColors.darkInk.withValues(alpha: 0.1)),
              ),
            ),
            child: Text(
              cat['name']?.toString() ?? '',
              style: TextStyle(
                fontSize: wide ? 14 : 12,
                fontWeight: FontWeight.w700,
                color: active
                    ? (isDark ? AuraColors.darkCanvas : AuraColors.lightInk)
                    : muted,
              ),
            ),
          ),
        ),
      );
    }).toList();

    final list = CustomScrollView(
      key: _listKey,
      controller: _scroll,
      slivers: [
        if (!wide)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: title,
              ),
            ),
          ),

        // Search and categories stay within reach under frosted glass.
        PinnedHeaderSliver(
          child: AnimatedBuilder(
            animation: _scroll,
            // Clear at rest so the backdrop shows; frosted once pinned.
            builder: (_, bar) {
              final t = _scroll.hasClients
                  ? ((_scroll.offset - 24) / 48).clamp(0.0, 1.0)
                  : 0.0;
              return ClipRRect(
                borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(wide ? 24 : 0)),
                child: BackdropFilter(
                  enabled: t > 0,
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: ColoredBox(
                    color: canvas.withValues(alpha: 0.78 * t),
                    child: bar,
                  ),
                ),
              );
            },
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  side, wide ? 30 : 12, side, wide ? 18 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                        child: TextField(
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      onChanged: (_) {
                        setState(() {});
                        _toTop();
                      },
                      decoration: InputDecoration(
                        hintText: 'Кофе, үрний сорт, брэнд эсвэл улс хайх...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close_rounded, size: 18),
                              )
                            : null,
                      ),
                    )),
                    // Wide windows keep the filters open in a sidebar.
                    if (!wide) const SizedBox(width: 8),
                    if (!wide)
                      IconButton.filled(
                        tooltip:
                            _filtersOpen ? 'Шүүлтүүр хаах' : 'Шүүлтүүр нээх',
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          shape: const CircleBorder(),
                          backgroundColor: _filtersOpen
                              ? AuraColors.amberGold
                              : (isDark
                                  ? AuraColors.darkSurface
                                  : AuraColors.lightSurface),
                          foregroundColor:
                              _filtersOpen ? AuraColors.darkInk : ink,
                          side: BorderSide(
                              color:
                                  AuraColors.amberGold.withValues(alpha: .45)),
                        ),
                        icon: const Icon(Icons.tune_rounded),
                        isSelected: _filtersOpen,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _filtersOpen = !_filtersOpen);
                          if (_filtersOpen) _toTop();
                        },
                      ),
                  ]),
                  const SizedBox(height: 12),
                  // A mouse cannot swipe a row sideways: show them all.
                  if (wide)
                    Wrap(runSpacing: 8, children: categoryChips)
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: categoryChips),
                    ),
                ],
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SmoothHeight(
                  child: SizedBox(
                    width: double.infinity,
                    child: _filtersOpen && !wide
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _filterPanel(rawProducts),
                          )
                        : null,
                  ),
                ),
                if (minPrice != null && maxPrice != null && minPrice > maxPrice)
                  const Text(
                      'Доод үнэ дээд үнээс их байна. Үнийн хязгаараа шалгана уу.'),
                if (!wide) count,
                if (!wide) const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding:
              EdgeInsets.fromLTRB(side, wide ? 12 : 0, side, wide ? 110 : 140),
          sliver: SliverGrid(
            gridDelegate: CoffeeCard.gridFor(context),
            delegate: SliverChildBuilderDelegate(
              (_, idx) => RevealOnScroll(
                key: ValueKey('card-${filtered[idx]['id']}'),
                delay: AuraMotion.stagger * (idx % (wide ? 3 : 2)),
                child: CoffeeCard(product: filtered[idx]),
              ),
              childCount: filtered.length,
              // Cards that survive a filter move over without replaying.
              findChildIndexCallback: (key) {
                final value = (key as ValueKey).value.toString();
                return idToIndex[int.tryParse(value.substring(5))];
              },
            ),
          ),
        ),
      ],
    );

    if (!wide) return list;
    return Padding(
      padding: EdgeInsets.only(
        left: AuraLayout.gutter(context),
        right: AuraLayout.gutter(context) - side,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 308,
            child: ListView(
              primary: false,
              padding: const EdgeInsets.only(top: 34, bottom: 60),
              children: [
                ...title,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerLeft, child: count),
                const SizedBox(height: 24),
                _filterPanel(rawProducts),
              ],
            ),
          ),
          const SizedBox(width: 28),
          Expanded(child: list),
        ],
      ),
    );
  }
}

class _MenuSkeleton extends StatelessWidget {
  const _MenuSkeleton();

  @override
  Widget build(BuildContext context) {
    return AuraShimmer(
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: AuraLayout.gutter(context, narrow: 0)),
        child: CustomScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              sliver: SliverList.list(children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: AuraShimmer.block(context, height: 32, width: 190),
                ),
                const SizedBox(height: 18),
                AuraShimmer.block(context, height: 50, radius: 18),
                const SizedBox(height: 14),
                AuraShimmer.block(context, height: 34, radius: 99),
              ]),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid.builder(
                gridDelegate: CoffeeCard.gridFor(context),
                itemCount: 6,
                itemBuilder: (_, __) => AuraShimmer.block(context, radius: 24),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
