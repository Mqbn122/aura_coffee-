import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/layout/aura_layout.dart';
import 'core/motion/aura_motion.dart';
import 'core/state/aura_providers.dart';
import 'core/theme/aura_theme.dart';
import 'core/widgets/aura_background.dart';
import 'core/widgets/aura_curved_nav.dart';
import 'core/widgets/aura_tab_stack.dart';
import 'core/widgets/aura_top_nav.dart';
import 'core/widgets/cart_drawer_sheet.dart';
import 'core/widgets/floating_cart_bar.dart';
import 'core/widgets/fly_to_cart_layer.dart';
import 'core/widgets/snowflake_cursor_overlay.dart';
import 'features/home/home_screen.dart';
import 'features/menu/menu_screen.dart';
import 'features/orders/orders_screen.dart';
import 'features/profile/profile_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final scope = ProviderContainer();
  // Show the app right away; the saved session is restored in the background
  // instead of holding a blank screen until the server answers.
  runApp(UncontrolledProviderScope(
      container: scope, child: const AuraCoffeeApp()));
  _restoreSession(scope);
}

Future<void> _restoreSession(ProviderContainer scope) async {
  try {
    final profile = await scope.read(apiClientProvider).restoreProfile();
    if (scope.read(userProfileProvider) == null) {
      scope.read(userProfileProvider.notifier).state = profile;
    }
  } catch (_) {
    // A saved session can be unavailable while the backend is offline.
  }
}

class AuraCoffeeApp extends ConsumerWidget {
  const AuraCoffeeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'AURA COFFEE',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: AuraTheme.lightTheme,
      darkTheme: AuraTheme.darkTheme,
      home: const AuraMainShell(),
    );
  }
}

class AuraMainShell extends ConsumerWidget {
  const AuraMainShell({super.key});

  static const _pages = [
    HomeScreen(),
    MenuScreen(),
    OrdersScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(navIndexProvider);
    final mode = ref.watch(themeModeProvider);
    final isDark = mode == ThemeMode.dark;
    final cartCount =
        ref.watch(cartProvider).fold<int>(0, (s, i) => s + i.quantity);
    final cartKey = ref.watch(cartTargetKeyProvider);

    final wide = AuraLayout.isWide(context);
    final signedIn = ref.watch(userProfileProvider.select((u) => u != null));
    void goTo(int i) => ref.read(navIndexProvider.notifier).state = i;

    final Widget logo = GestureDetector(
      onTap: () => ref.read(navIndexProvider.notifier).state = 0,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.coffee_rounded,
              color: AuraColors.amberGold, size: wide ? 28 : 22),
          const SizedBox(width: 8),
          Text(
            'AURA COFFEE',
            style: GoogleFonts.playfairDisplay(
              fontWeight: FontWeight.w700,
              fontSize: wide ? 23 : 18,
              letterSpacing: 0.6,
              color: isDark ? AuraColors.lightInk : AuraColors.darkInk,
            ),
          ),
        ],
      ),
    );

    // Single Global Dark / Light Theme Toggle
    final Widget themeButton = IconButton(
      tooltip:
          isDark ? 'Сүүн өглөө (цайвар горим)' : 'Эспрессо шөнө (бараан горим)',
      onPressed: () {
        ref.read(themeModeProvider.notifier).state =
            isDark ? ThemeMode.light : ThemeMode.dark;
      },
      icon: Icon(
        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
        size: 20,
        color: isDark ? AuraColors.caramelAccent : AuraColors.darkInk,
      ),
    );

    // Cart Button with GlobalKey for FlyToCartLayer
    final Widget cartButton = GestureDetector(
      key: cartKey,
      onTap: () => showCartDrawerSheet(context),
      child: ValueListenableBuilder(
        valueListenable: FlyToCartLayer.landings,
        builder: (_, landed, child) =>
            SpringPop(trigger: landed, child: child!),
        child: Container(
          padding: EdgeInsets.symmetric(
              horizontal: wide ? 20 : 13, vertical: wide ? 12 : 7),
          decoration: BoxDecoration(
            color: isDark ? AuraColors.darkElevated : AuraColors.darkInk,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AuraColors.caramelAccent.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.shopping_bag_outlined,
                  size: 15, color: AuraColors.lightInk),
              const SizedBox(width: 6),
              Text(
                'Сагс ($cartCount)',
                style: TextStyle(
                  fontSize: wide ? 14.5 : 12,
                  fontWeight: FontWeight.w700,
                  color: AuraColors.lightInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return SnowflakeCursorOverlay(
      isDark: isDark,
      child: AuraBackground(
        shift: index * 1.1,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          appBar: wide
              ? AuraTopNav(
                  currentIndex: index,
                  onTap: goTo,
                  logo: logo,
                  actions: [
                    IconButton(
                      tooltip: 'Хайх',
                      onPressed: () {
                        ref.read(menuPresetFilterProvider.notifier).state =
                            const MenuPresetFilter(focusSearch: true);
                        goTo(1);
                      },
                      icon: Icon(
                        Icons.search_rounded,
                        size: 22,
                        color: isDark
                            ? AuraColors.caramelAccent
                            : AuraColors.darkInk,
                      ),
                    ),
                    const SizedBox(width: 4),
                    themeButton,
                    const SizedBox(width: 12),
                    cartButton,
                  ],
                )
              : AppBar(
                  backgroundColor: isDark
                      ? AuraColors.darkCanvas.withValues(alpha: 0.42)
                      : AuraColors.lightCanvas.withValues(alpha: 0.5),
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  title: logo,
                  actions: [
                    themeButton,
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: cartButton,
                    ),
                  ],
                ),
          body: Stack(
            children: [
              Positioned.fill(
                child: SafeArea(
                  bottom: false,
                  child: AuraTabStack(
                    index: index,
                    length: _pages.length,
                    builder: (_, i) => Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                            maxWidth: i < 2
                                ? (wide ? double.infinity : 1200)
                                : (!wide
                                    ? 720
                                    : (i == 3 && !signedIn ? 560 : 820))),
                        child: _pages[i],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: wide ? AuraLayout.gutter(context) - 16 : 0,
                bottom: wide ? 20 : 6,
                child: Align(
                  alignment: wide ? Alignment.centerRight : Alignment.center,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 420 : 720),
                    child: const FloatingCartBar(),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar:
              wide ? null : AuraCurvedNav(currentIndex: index, onTap: goTo),
        ),
      ),
    );
  }
}
