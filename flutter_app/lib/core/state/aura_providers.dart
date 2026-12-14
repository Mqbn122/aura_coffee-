import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import '../network/api_client.dart';

const int kFreeDeliveryThresholdMnt = 45000;
const int kDeliveryFeeMnt = 4500;
const int kExtraShotPriceMnt = 1500;

final apiClientProvider = Provider<AuraApiClient>((ref) => AuraApiClient());

/// Global key on top AppBar Cart button so FlyToCartLayer flies directly into it.
final cartTargetKeyProvider = Provider<GlobalKey>((ref) => GlobalKey());

final navIndexProvider = StateProvider<int>((ref) => 0);

/// Single global Dark/Light ThemeMode (obeyed consistently across every screen).
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

final orderTypeProvider = StateProvider<String>((ref) => 'pickup');
final selectedBranchIdProvider = StateProvider<int?>((ref) => null);
final userProfileProvider = StateProvider<Map<String, dynamic>?>((ref) => null);
final favoritesProvider = FutureProvider<Map<int, int>>((ref) async {
  if (ref.watch(userProfileProvider) == null) return {};
  return ref.read(apiClientProvider).fetchFavorites();
});

final addressListProvider = FutureProvider.autoDispose<List<dynamic>>((ref) async {
  if (ref.watch(userProfileProvider.select((v) => v?['id'])) == null) return [];
  final dio = ref.read(apiClientProvider).dio;
  final rows = <dynamic>[];
  String? url = '/api/addresses/';
  while (url != null) {
    final data = (await dio.get(url)).data;
    rows.addAll(data['results'] as List);
    url = data['next'] as String?;
  }
  return rows;
});

final ordersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  if (ref.watch(userProfileProvider) == null) return [];
  // Re-fetch every 5s so status changes made in Django admin show up live.
  Timer? refresh;
  var disposed = false;
  ref.onDispose(() {
    disposed = true;
    refresh?.cancel();
  });
  try {
    return await ref.read(apiClientProvider).fetchOrders();
  } finally {
    if (!disposed) refresh = Timer(const Duration(seconds: 5), ref.invalidateSelf);
  }
});

class MenuPresetFilter {
  final String productType;
  final String categorySlug;
  final bool focusSearch;

  const MenuPresetFilter({
    this.productType = 'all',
    this.categorySlug = 'all',
    this.focusSearch = false,
  });
}

final menuPresetFilterProvider =
    StateProvider<MenuPresetFilter>((ref) => const MenuPresetFilter());

class CartItemModel {
  final String cartKey;
  final int productId;
  final int variantId;
  final String name;
  final String brand;
  final int unitPrice;
  final int quantity;
  final String imageUrl;
  final String optionsSummary;
  final Map<String, dynamic> rawOptions;

  const CartItemModel({
    required this.cartKey,
    required this.productId,
    required this.variantId,
    required this.name,
    required this.brand,
    required this.unitPrice,
    required this.quantity,
    required this.imageUrl,
    this.optionsSummary = '',
    this.rawOptions = const {},
  });

  CartItemModel copyWith({int? quantity}) => CartItemModel(
        cartKey: cartKey,
        productId: productId,
        variantId: variantId,
        name: name,
        brand: brand,
        unitPrice: unitPrice,
        quantity: quantity ?? this.quantity,
        imageUrl: imageUrl,
        optionsSummary: optionsSummary,
        rawOptions: rawOptions,
      );
}

class CartNotifier extends StateNotifier<List<CartItemModel>> {
  CartNotifier() : super(const []);

  void addProduct(Map<String, dynamic> product) {
    final variants = (product['variants'] as List?) ?? [];
    final firstVariant = variants.isNotEmpty
        ? Map<String, dynamic>.from(variants.first as Map)
        : null;
    final variantId =
        (firstVariant?['id'] as num?)?.toInt() ?? (product['id'] as num?)?.toInt() ?? 1;
    final basePrice = (firstVariant?['price'] as num?)?.toInt() ??
        (product['base_price'] as num?)?.toInt() ??
        0;

    addCustomized(
      product: product,
      variantId: variantId,
      sizeLabel: firstVariant?['size_or_weight']?.toString() ?? '',
      unitPrice: basePrice,
      quantity: 1,
      optionsSummary: firstVariant?['size_or_weight']?.toString() ?? '',
      rawOptions: const {},
    );
  }

  void addCustomized({
    required Map<String, dynamic> product,
    required int variantId,
    required String sizeLabel,
    required int unitPrice,
    required int quantity,
    required String optionsSummary,
    required Map<String, dynamic> rawOptions,
  }) {
    // Every choice counts (syrup and packaging too): lines merge only when the
    // drink is identical, so each keeps its own price and options.
    final choices = rawOptions.entries.map((e) => '${e.key}=${e.value}').toList()
      ..sort();
    final key = [variantId, optionsSummary, ...choices].join('::');
    final idx = state.indexWhere((c) => c.cartKey == key);
    if (idx >= 0) {
      final updated = [...state];
      updated[idx] = updated[idx].copyWith(quantity: updated[idx].quantity + quantity);
      state = updated;
    } else {
      state = [
        ...state,
        CartItemModel(
          cartKey: key,
          productId: (product['id'] as num?)?.toInt() ?? 0,
          variantId: variantId,
          name: product['name']?.toString() ?? 'Кофе',
          brand: product['brand']?.toString() ?? 'AURA Roastery',
          unitPrice: unitPrice,
          quantity: quantity,
          imageUrl: product['image_url']?.toString() ?? 'assets/images/latte_art.jpg',
          optionsSummary: [
            if (sizeLabel.isNotEmpty) sizeLabel,
            if (optionsSummary.isNotEmpty && optionsSummary != sizeLabel) optionsSummary,
          ].join(' · '),
          rawOptions: rawOptions,
        ),
      ];
    }
  }

  void updateQty(String cartKey, int delta) {
    final next = <CartItemModel>[];
    for (final item in state) {
      if (item.cartKey == cartKey) {
        final q = item.quantity + delta;
        if (q > 0) next.add(item.copyWith(quantity: q));
      } else {
        next.add(item);
      }
    }
    state = next;
  }

  void clear() => state = const [];
}

final cartProvider =
    StateNotifierProvider<CartNotifier, List<CartItemModel>>((ref) => CartNotifier());

final dashboardHomeProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  Timer? refresh;
  var disposed = false;
  ref.onDispose(() {
    disposed = true;
    refresh?.cancel();
  });
  try {
    return await ref.read(apiClientProvider).fetchDashboardHome();
  } finally {
    if (!disposed) refresh = Timer(const Duration(seconds: 4), ref.invalidateSelf);
  }
});

/// A choice on the product page: (name, extra price).
typedef DrinkOption = (String, int);

/// Milk, syrup and packaging as priced by the server.
class DrinkOptions {
  const DrinkOptions({
    this.milks = const [
      ('Энгийн сүү', 0),
      ('Овъёос сүү (Oat)', 2000),
      ('Бүйлс сүү (Almond)', 2000),
      ('Лактозгүй сүү', 1500),
      ('Сүүгүй', 0),
    ],
    this.syrups = const [
      ('Сиропгүй', 0),
      ('Карамель сироп', 1200),
      ('Ваниль сироп', 1200),
      ('Самар сироп', 1200),
    ],
    this.packaging = const [
      ('Авч явах аяга (Таг + хүрээ)', 0),
      ('Давхар ханатай термо аяга', 500),
      ('Цаасан уут + тавиур', 1000),
    ],
  });

  factory DrinkOptions.fromDashboard(Map<String, dynamic>? dashboard) {
    const fallback = DrinkOptions();
    final json = dashboard?['drink_options'];
    if (json is! Map) return fallback;
    List<DrinkOption> rows(String key, List<DrinkOption> otherwise) {
      final list = json[key];
      if (list is! List || list.isEmpty) return otherwise;
      return [
        for (final row in list)
          (row['name'].toString(), (row['extra_price'] as num).toInt()),
      ];
    }

    return DrinkOptions(
      milks: rows('milks', fallback.milks),
      syrups: rows('syrups', fallback.syrups),
      packaging: rows('packaging', fallback.packaging),
    );
  }

  final List<DrinkOption> milks;
  final List<DrinkOption> syrups;
  final List<DrinkOption> packaging;
}

/// Stars of one product plus the member's own review; refetched on sign-in.
final reviewSummaryProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, product) {
  ref.watch(userProfileProvider.select((u) => u?['id']));
  return ref.read(apiClientProvider).fetchReviewSummary(product);
});

int reviewCount(Map<String, dynamic> product) =>
    (product['review_count'] as num?)?.toInt() ?? 0;

/// "4.7 (12)", or "Шинэ" until somebody has reviewed the product.
String ratingLabel(Map<String, dynamic> product) {
  final rating = product['rating'] as num?;
  final count = reviewCount(product);
  return rating == null || count == 0
      ? 'Шинэ'
      : '${rating.toStringAsFixed(1)} ($count)';
}

String formatMNT(num value) {
  final fmt = NumberFormat('#,###', 'en_US');
  return '${fmt.format(value.round())}₮';
}

String getTimeGreetingMn(int hour, [String? userName]) {
  String greeting = 'Сайн байна уу';
  if (hour >= 5 && hour < 12) {
    greeting = 'Өглөөний мэнд';
  } else if (hour >= 12 && hour < 18) {
    greeting = 'Өдрийн мэнд';
  } else if (hour >= 18 && hour < 23) {
    greeting = 'Оройн мэнд';
  } else {
    greeting = 'Шөнийн мэнд';
  }
  final clean = (userName ?? '').trim().split(RegExp(r'\s+')).first;
  return clean.isNotEmpty ? '$greeting, $clean' : greeting;
}
