import 'dart:io';

import 'package:aura_coffee/core/network/api_client.dart';
import 'package:aura_coffee/core/state/aura_providers.dart';
import 'package:aura_coffee/core/theme/aura_theme.dart';
import 'package:aura_coffee/core/widgets/aura_tab_stack.dart';
import 'package:aura_coffee/core/widgets/coffee_card.dart';
import 'package:aura_coffee/core/widgets/coffee_pour_cup.dart';
import 'package:aura_coffee/core/widgets/floating_cart_bar.dart';
import 'package:aura_coffee/features/menu/menu_screen.dart';
import 'package:aura_coffee/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

Map<String, dynamic> product(int id) => {
      'id': id,
      'name': 'Кофе $id',
      'brand': 'AURA',
      'product_type': 'drink',
      'temperature_option': 'both',
      'base_price': 8000,
      'rating': 4.9,
      'is_available': true,
      'category_slug': id.isEven ? 'latte' : 'other',
      'image_url': 'assets/images/latte_art.jpg',
      'variants': [
        {'id': id, 'size_or_weight': 'Дунд (350мл)', 'price': 8000},
      ],
    };

class FakeApi extends AuraApiClient {
  @override
  Future<Map<String, dynamic>> fetchDashboardHome() async => {
        'featured_products': [for (int i = 1; i <= 5; i++) product(i)],
        'products': [for (int i = 1; i <= 12; i++) product(i)],
        'categories': [
          {'slug': 'latte', 'name': 'Latte'},
        ],
        'branches': [],
      };
}

Future<ProviderContainer> pumpTabs(WidgetTester tester, Size size,
    {bool reduceMotion = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final scope = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(FakeApi())]);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: scope,
    child: MaterialApp(
      theme: AuraTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: Consumer(
        builder: (_, ref, __) => Scaffold(
          body: AuraTabStack(
            index: ref.watch(navIndexProvider),
            length: 2,
            // The second tab shows products that are also on Home.
            builder: (_, i) => i == 0
                ? const HomeScreen()
                : GridView(
                    gridDelegate: CoffeeCard.gridDelegate,
                    children: [
                      for (int i = 1; i <= 5; i++)
                        CoffeeCard(product: product(i)),
                    ],
                  ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump();
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return scope;
}

Future<void> finish(WidgetTester tester, ProviderContainer scope) async {
  await tester.pumpWidget(const SizedBox());
  scope.dispose();
  await tester.pump(const Duration(seconds: 5));
}

Future<void> run(WidgetTester tester, int frames) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  // The default test font is twice as wide as real text; lay out with Roboto.
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final file = File('${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    final bytes = ByteData.sublistView(file.readAsBytesSync());
    for (final family in ['Manrope', 'PlayfairDisplay']) {
      for (final weight in [
        'regular',
        '500',
        '600',
        '700',
        '800',
        '900',
        'italic',
        '500italic',
        '600italic'
      ]) {
        await (FontLoader('${family}_$weight')..addFont(Future.value(bytes)))
            .load();
      }
    }
    await (FontLoader('Roboto')..addFont(Future.value(bytes))).load();
  });

  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('opens and closes a product at $size', (tester) async {
      final scope = await pumpTabs(tester, size);
      // Visit the second tab so both tabs hold the same products.
      scope.read(navIndexProvider.notifier).state = 1;
      await run(tester, 30);
      await tester.tap(find.text('Кофе 2').last);
      await tester.pump();
      await run(tester, 10);
      expect(find.byType(CoffeePourCup), findsNothing);
      await run(tester, 40);
      expect(find.byType(CoffeePourCup), findsOneWidget);
      await tester.tap(find.byTooltip('Хаах'));
      await tester.pump();
      await run(tester, 50);
      expect(find.byType(CoffeePourCup), findsNothing);
      expect(tester.takeException(), isNull);
      await finish(tester, scope);
    });

    testWidgets('home scrolls through every section at $size', (tester) async {
      final scope = await pumpTabs(tester, size);
      for (int i = 0; i < 12; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -220));
        await run(tester, 12);
      }
      expect(find.text('Тансаг амт, тайван орчин'), findsOneWidget);
      // A data refresh must not disturb the screen.
      await tester.pump(const Duration(seconds: 4));
      await run(tester, 4);
      expect(tester.takeException(), isNull);
      await finish(tester, scope);
    });
  }

  testWidgets('cards landing in view on the last scroll frame still appear',
      (tester) async {
    final scope = await pumpTabs(tester, const Size(1280, 800));
    final scrollable = tester.state<ScrollableState>(find
        .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable))
        .first);
    final card = find.byType(CoffeeCard, skipOffstage: false);
    expect(card, findsWidgets);
    final view = tester.getRect(find.byType(CustomScrollView));
    expect(tester.getTopLeft(card.first).dy, greaterThanOrEqualTo(view.bottom),
        reason: 'cards must start below the fold');
    // One jump, no further scroll events.
    scrollable.position.jumpTo(520);
    await run(tester, 60);
    expect(tester.getTopLeft(card.first).dy, lessThan(view.bottom * 0.9));
    for (final element in card.evaluate()) {
      final fade = find
          .ancestor(
              of: find.byElementPredicate((e) => e == element),
              matching: find.byType(FadeTransition))
          .first;
      expect(tester.widget<FadeTransition>(fade).opacity.value, 1.0);
    }
    await finish(tester, scope);
  });

  testWidgets('reduced motion shows everything at once', (tester) async {
    final scope =
        await pumpTabs(tester, const Size(390, 844), reduceMotion: true);
    scope.read(navIndexProvider.notifier).state = 1;
    await run(tester, 30);
    await tester.tap(find.text('Кофе 2').last);
    await tester.pump();
    await tester.pump();
    expect(find.byType(CoffeePourCup), findsOneWidget);
    expect(tester.takeException(), isNull);
    await finish(tester, scope);
  });

  Future<ProviderContainer> pumpPage(WidgetTester tester, Widget page,
      {Size size = const Size(390, 844), bool reduceMotion = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(FakeApi())]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        theme: AuraTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data:
              MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Scaffold(body: page),
      ),
    ));
    await tester.pump();
    await run(tester, 90);
    return scope;
  }

  testWidgets('menu keeps search pinned and filters while scrolled',
      (tester) async {
    final scope = await pumpPage(tester, const MenuScreen());
    expect(find.text('Нийт 12 бүтээгдэхүүн'), findsOneWidget);
    for (int i = 0; i < 4; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -220));
      await run(tester, 20);
    }
    expect(
        tester.getTopLeft(find.byType(TextField)).dy, inInclusiveRange(0, 40));
    await tester.tap(find.text('Latte'));
    await run(tester, 80);
    expect(find.text('Нийт 6 бүтээгдэхүүн'), findsOneWidget);
    // Choosing a category brings the results into view.
    expect(find.text('Кофе 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Шүүлтүүр нээх'));
    await run(tester, 60);
    expect(find.text('Зөвхөн бэлэн', skipOffstage: false), findsOneWidget);
    await tester.tap(find.byTooltip('Шүүлтүүр хаах'));
    await run(tester, 60);
    expect(tester.takeException(), isNull);
    await finish(tester, scope);
  });

  testWidgets('typing a search does not replay cards that stay',
      (tester) async {
    final scope = await pumpPage(tester, const MenuScreen());
    double opacity() => tester
        .widget<FadeTransition>(find
            .ancestor(
                of: find.text('Кофе 2'), matching: find.byType(FadeTransition))
            .first)
        .opacity
        .value;
    expect(opacity(), 1);
    await tester.enterText(find.byType(TextField).first, 'Кофе 2');
    await tester.pump();
    expect(find.text('Нийт 1 бүтээгдэхүүн'), findsOneWidget);
    final cards = find.byType(CoffeeCard);
    expect(cards, findsOneWidget);
    expect(
        tester
            .widget<FadeTransition>(find
                .ancestor(of: cards, matching: find.byType(FadeTransition))
                .first)
            .opacity
            .value,
        1);
    expect(tester.takeException(), isNull);
    await finish(tester, scope);
  });

  for (final reduce in [false, true]) {
    testWidgets('cart bar and sheet add, change and remove (reduce: $reduce)',
        (tester) async {
      final scope = await pumpPage(
          tester,
          const Align(
              alignment: Alignment.bottomCenter, child: FloatingCartBar()),
          reduceMotion: reduce);
      expect(find.text('Сагс'), findsNothing);
      final cart = scope.read(cartProvider.notifier);
      cart
        ..addProduct(product(1))
        ..addProduct(product(2));
      await run(tester, 60);
      expect(find.text('2 бүтээгдэхүүн'), findsOneWidget);
      await tester.tap(find.text('Сагс'));
      await run(tester, 60);
      expect(find.text('Кофе 1'), findsOneWidget);

      await tester.tap(find.text('Хүргэлт'));
      await run(tester, 40);
      expect(scope.read(orderTypeProvider), 'delivery');
      expect(find.text('Хүргүүлэх хаяг'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.remove_circle_outline_rounded).first);
      await run(tester, 2);
      expect(scope.read(cartProvider).length, 1);
      if (!reduce) {
        // Still collapsing, and no longer tappable.
        expect(find.text('Кофе 1'), findsOneWidget);
      }
      await run(tester, 40);
      expect(find.text('Кофе 1'), findsNothing);
      expect(find.text('Кофе 2'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.remove_circle_outline_rounded));
      await run(tester, 60);
      expect(find.text('Таны сагс хоосон байна'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await run(tester, 60);
      expect(find.text('Сагс'), findsNothing);

      // Comes back after having been emptied.
      cart.addProduct(product(3));
      await run(tester, 60);
      expect(find.text('1 бүтээгдэхүүн'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await finish(tester, scope);
    });
  }

  testWidgets('tabs switch both ways, quickly, and keep their state',
      (tester) async {
    final scope = await pumpTabs(tester, const Size(390, 844));
    final nav = scope.read(navIndexProvider.notifier);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await run(tester, 30);
    for (final i in [1, 0, 1, 0]) {
      nav.state = i;
      await run(tester, 5);
    }
    await run(tester, 60);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(
        tester
            .state<ScrollableState>(find
                .descendant(
                    of: find.byType(CustomScrollView),
                    matching: find.byType(Scrollable))
                .first)
            .position
            .pixels,
        greaterThan(100));
    expect(tester.takeException(), isNull);
    await finish(tester, scope);
  });
}
