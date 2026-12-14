import 'dart:io';

import 'package:aura_coffee/core/network/api_client.dart';
import 'package:aura_coffee/core/state/aura_providers.dart';
import 'package:aura_coffee/core/widgets/aura_curved_nav.dart';
import 'package:aura_coffee/core/widgets/aura_top_nav.dart';
import 'package:aura_coffee/core/widgets/coffee_card.dart';
import 'package:aura_coffee/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

Map<String, dynamic> product(int id) => {
      'id': id,
      'name': 'Кофе $id',
      'brand': 'AURA Roastery',
      'origin_country': 'Этиоп',
      'flavor_notes': 'Карамель, самар',
      'product_type': 'drink',
      'temperature_option': 'both',
      'base_price': 10500,
      'rating': 4.9,
      'is_available': true,
      'category_slug': 'latte',
      'image_url': 'assets/images/latte_art.jpg',
      'variants': [
        {'id': id, 'size_or_weight': 'Дунд (350мл)', 'price': 10500},
      ],
    };

class FakeApi extends AuraApiClient {
  @override
  Future<Map<String, dynamic>> fetchDashboardHome() async => {
        'featured_products': [for (int i = 1; i <= 6; i++) product(i)],
        'products': [for (int i = 1; i <= 18; i++) product(i)],
        'categories': [
          {'slug': 'latte', 'name': 'Latte'},
          for (int i = 1; i <= 10; i++) {'slug': 'c$i', 'name': 'Ангилал $i'},
        ],
        'branches': [],
      };
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final bytes = ByteData.sublistView(File(
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf')
        .readAsBytesSync());
    for (final family in ['Manrope', 'PlayfairDisplay']) {
      for (final w in [
        'regular',
        '500',
        '600',
        '700',
        '800',
        '900',
        'italic',
        '500italic',
      ]) {
        await (FontLoader('${family}_$w')..addFont(Future.value(bytes))).load();
      }
    }
    await (FontLoader('Roboto')..addFont(Future.value(bytes))).load();
  });

  Future<void> run(WidgetTester tester, [int frames = 60]) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<ProviderContainer> start(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(FakeApi())]);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: scope, child: const AuraCoffeeApp()));
    await run(tester);
    return scope;
  }

  Future<void> stop(WidgetTester tester, ProviderContainer scope) async {
    await tester.pumpWidget(const SizedBox());
    scope.dispose();
    await tester.pump(const Duration(seconds: 6));
  }

  const sizes = [
    Size(390, 844),
    Size(768, 1024),
    Size(999, 800),
    Size(1000, 700),
    Size(1280, 720),
    Size(1776, 1000),
    Size(2560, 1300),
  ];

  for (final size in sizes) {
    testWidgets('every page fits at ${size.width.toInt()}px', (tester) async {
      final wide = size.width >= 1000;
      final scope = await start(tester, size);
      expect(find.byType(AuraTopNav), wide ? findsOneWidget : findsNothing);
      expect(find.byType(AuraCurvedNav), wide ? findsNothing : findsOneWidget);

      for (int i = 0; i < 10; i++) {
        await tester.drag(
            find.byType(CustomScrollView).first, const Offset(0, -350),
            warnIfMissed: false);
        await run(tester, 8);
      }
      expect(tester.takeException(), isNull, reason: 'home');
      for (int tab = 1; tab < 4; tab++) {
        scope.read(navIndexProvider.notifier).state = tab;
        await run(tester);
        expect(tester.takeException(), isNull, reason: 'tab $tab');
      }

      scope.read(navIndexProvider.notifier).state = 1;
      await run(tester);
      scope.read(cartProvider.notifier).addProduct(product(1));
      await run(tester);
      await tester.tap(find.textContaining('Сагс (1)'));
      await run(tester);
      final title = tester.getTopLeft(find.text('Таны сагс'));
      if (wide) {
        expect(title.dx, greaterThan(size.width - 480), reason: 'side cart');
        expect(title.dy, lessThan(60));
      }
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await run(tester);
      expect(find.text('Таны сагс'), findsNothing);
      expect(tester.takeException(), isNull, reason: 'cart');
      await stop(tester, scope);
    });
  }

  testWidgets('wide menu keeps filters open beside larger cards',
      (tester) async {
    final scope = await start(tester, const Size(1776, 1000));
    await tester.tap(find.descendant(
        of: find.byType(AuraTopNav), matching: find.text('Цэс')));
    await run(tester);
    expect(scope.read(navIndexProvider), 1);
    expect(find.text('Роастери брэнд'), findsOneWidget);
    expect(find.byTooltip('Шүүлтүүр нээх'), findsNothing);
    final card = tester.getRect(find.byType(CoffeeCard).hitTestable().first);
    expect(card.left, greaterThan(500));
    expect(card.width, greaterThan(280));
    // Every category is reachable with a mouse.
    expect(find.text('Ангилал 10').hitTestable(), findsOneWidget);
    await stop(tester, scope);
  });

  testWidgets('resizing across the breakpoint keeps page, search and cart',
      (tester) async {
    final scope = await start(tester, const Size(1400, 900));
    scope.read(navIndexProvider.notifier).state = 1;
    scope.read(cartProvider.notifier).addProduct(product(2));
    await run(tester);
    final search = find.byWidgetPredicate((w) =>
        w is TextField && (w.decoration?.hintText ?? '').contains('хайх'));
    await tester.enterText(search, 'Кофе 12');
    await run(tester);
    expect(find.text('Нийт 1 бүтээгдэхүүн'), findsOneWidget);
    for (final width in [800.0, 1400.0, 390.0, 1100.0]) {
      tester.view.physicalSize = Size(width, 900);
      await run(tester);
      expect(scope.read(navIndexProvider), 1);
      expect(find.text('Нийт 1 бүтээгдэхүүн'), findsOneWidget);
      expect(find.textContaining('Сагс (1)'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$width');
    }
    await stop(tester, scope);
  });

  testWidgets('resizing while a product or the cart is open', (tester) async {
    final scope = await start(tester, const Size(1400, 900));
    scope.read(navIndexProvider.notifier).state = 1;
    await run(tester);
    await tester.tap(find.byType(CoffeeCard).hitTestable().first);
    await run(tester, 80);
    for (final width in [700.0, 1400.0, 390.0, 1000.0]) {
      tester.view.physicalSize = Size(width, 900);
      await run(tester);
      expect(find.byTooltip('Хаах'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'product $width');
    }
    await tester.tap(find.byTooltip('Хаах'));
    await run(tester, 80);
    scope.read(cartProvider.notifier).addProduct(product(2));
    await run(tester);
    await tester.tap(find.textContaining('Сагс (1)'));
    await run(tester);
    for (final width in [390.0, 1400.0]) {
      tester.view.physicalSize = Size(width, 900);
      await run(tester);
      expect(find.text('Таны сагс'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'cart $width');
    }
    await stop(tester, scope);
  });
}
