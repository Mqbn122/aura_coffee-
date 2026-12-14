import 'package:aura_coffee/core/state/aura_providers.dart';
import 'package:aura_coffee/core/theme/aura_theme.dart';
import 'package:aura_coffee/core/widgets/product_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const latte = {
  'id': 1,
  'name': 'Latte',
  'product_type': 'drink',
  'base_price': 8000,
  'image_url': 'assets/images/latte_art.jpg',
  'variants': [
    {'id': 11, 'size_or_weight': 'Дунд (350мл)', 'price': 8000},
  ],
};
const bean = {
  'id': 2,
  'name': 'Yirgacheffe',
  'product_type': 'bean',
  'base_price': 30000,
  'image_url': 'assets/images/beans_pack.jpg',
  'variants': [
    {'id': 22, 'size_or_weight': '250г', 'price': 30000},
  ],
};

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// Opens the product page, taps [choices], and adds to the cart.
  Future<void> order(WidgetTester tester, Map<String, dynamic> product,
      [List<String> choices = const []]) async {
    await tester.tap(find.text(product['name'] as String));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    for (final text in choices) {
      final option = find.textContaining(text).last;
      await tester.ensureVisible(option);
      await tester.pump();
      await tester.tap(option);
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.textContaining('Сагсанд нэмэх'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
  }

  Future<ProviderContainer> start(WidgetTester tester,
      [Map<String, dynamic> drink = latte]) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = ProviderContainer(overrides: [
      dashboardHomeProvider.overrideWith((ref) async => <String, dynamic>{}),
    ]);
    addTearDown(scope.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        theme: AuraTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(children: [
              for (final p in [drink, bean])
                TextButton(
                  onPressed: () => showProductDetailSheet(context, p),
                  child: Text(p['name'] as String),
                ),
            ]),
          ),
        ),
      ),
    ));
    return scope;
  }

  testWidgets('syrup and packaging make a separate, correctly priced line',
      (tester) async {
    final scope = await start(tester);
    await order(tester, latte);
    await order(tester, latte, ['Карамель сироп']);
    await order(tester, latte, ['Ваниль сироп']);
    await order(tester, latte, ['Давхар ханатай']);
    final cart = scope.read(cartProvider);
    expect(cart.map((i) => i.unitPrice), [8000, 9200, 9200, 8500]);
    expect(cart.map((i) => i.quantity), [1, 1, 1, 1]);
    expect(cart[1].rawOptions['syrupName'], 'Карамель сироп');
    expect(cart[2].rawOptions['syrupName'], 'Ваниль сироп');
    // The customer can tell the lines apart.
    expect(cart.map((i) => i.optionsSummary).toSet().length, 4);
    expect(cart[1].optionsSummary, contains('Карамель сироп'));
    expect(cart[3].optionsSummary, contains('термо аяга'));
  });

  testWidgets('identical choices still share one line', (tester) async {
    final scope = await start(tester);
    await order(tester, latte, ['Карамель сироп']);
    await order(tester, latte, ['Карамель сироп']);
    final cart = scope.read(cartProvider);
    expect(cart.single.quantity, 2);
    expect(cart.single.unitPrice, 9200);
  });

  testWidgets('beans from the card and from the page share one line',
      (tester) async {
    final scope = await start(tester);
    scope.read(cartProvider.notifier).addProduct(bean);
    await order(tester, bean);
    expect(scope.read(cartProvider).single.quantity, 2);
  });

  testWidgets('a leftover discount changes neither price nor look',
      (tester) async {
    final drink = {...latte, 'discount_percent': 10};
    final scope = await start(tester, drink);
    await order(tester, latte, ['Карамель сироп']);
    scope.read(cartProvider.notifier).addProduct(drink);
    expect(scope.read(cartProvider).map((i) => i.unitPrice), [9200, 8000]);
    expect(find.textContaining('%'), findsNothing);
  });

  test('options and prices come from the server', () {
    final options = DrinkOptions.fromDashboard({
      'drink_options': {
        'milks': [
          {'name': 'Кокосын сүү', 'extra_price': 2500},
        ],
        'syrups': [
          {'name': 'Сиропгүй', 'extra_price': 0},
        ],
        'packaging': [],
      },
    });
    expect(options.milks, [('Кокосын сүү', 2500)]);
    expect(options.syrups, [('Сиропгүй', 0)]);
    expect(options.packaging, const DrinkOptions().packaging);
    expect(DrinkOptions.fromDashboard(null).milks, const DrinkOptions().milks);
  });
}
