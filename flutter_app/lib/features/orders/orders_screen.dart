import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/state/aura_providers.dart';
import '../../core/theme/aura_theme.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  static const _steps = [
    ('received', 'Хүлээн авсан'),
    ('confirmed', 'Баталгаажсан'),
    ('preparing', 'Бэлтгэж байна'),
    ('ready', 'Бэлэн болсон'),
  ];

  int _stepIndex(String status) {
    switch (status) {
      case 'received':
        return 0;
      case 'confirmed':
        return 1;
      case 'preparing':
        return 2;
      case 'ready':
      case 'completed':
        return 3;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(ordersProvider);
    // Background refreshes keep showing the previous list (no spinner flash).
    if (!result.hasValue && !result.hasError) return const Center(child: CircularProgressIndicator());
    if (!result.hasValue) return Center(child: TextButton(
      onPressed: () => ref.invalidate(ordersProvider),
      child: const Text('Захиалга ачаалж чадсангүй. Дахин оролдох'),
    ));
    final orders = result.requireValue;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 140),
      children: [
        Text(
          'AURA COFFEE · ЗАХИАЛГА',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
            color: isDark ? AuraColors.caramelAccent : AuraColors.warmRoast,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Миний захиалгууд (${orders.length})',
          style: GoogleFonts.playfairDisplay(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
        const SizedBox(height: 18),

        if (orders.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: isDark
                    ? AuraColors.caramelAccent.withValues(alpha: 0.14)
                    : AuraColors.darkInk.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              children: [
                Lottie.asset('assets/lottie/hot_smiling_coffee.json', height: 100),
                const SizedBox(height: 12),
                Text(
                  'Одоогоор захиалга бүртгэгдээгүй байна',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink),
                ),
                const SizedBox(height: 6),
                Text(
                  'Цэснээс дуртай кофегоо сонгон захиалгаа өгөөрэй.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.read(navIndexProvider.notifier).state = 1,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AuraColors.amberGold,
                    foregroundColor: AuraColors.darkCanvas,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  child: const Text('Кофе захиалах', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          )
        else
          for (final order in orders)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark
                      ? AuraColors.caramelAccent.withValues(alpha: 0.18)
                      : AuraColors.darkInk.withValues(alpha: 0.08),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        order['order_number']?.toString() ?? 'AURA-ORDER',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink),
                      ),
                      Text(
                        formatMNT((order['total_amount'] as num?) ?? 0),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AuraColors.amberGold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Захиалсан бараанууд: "2 × Латте ........ 17,000₮"
                  for (final item in (order['items'] as List? ?? const []))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item['quantity'] ?? 1} × ${item['product_name_snapshot'] ?? ''}',
                              style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text(
                            formatMNT(num.tryParse('${item['subtotal']}') ?? 0),
                            style: TextStyle(color: muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  if ((order['items'] as List? ?? const []).isNotEmpty)
                    Divider(height: 20, color: muted.withValues(alpha: 0.2)),

                  if (order['order_type'] == 'pickup') ...[
                    Text("Очиж авах салбар · ${order['branch_name']}", style: TextStyle(color: ink, fontWeight: FontWeight.w600)),
                    if ((order['branch_address'] ?? '').toString().isNotEmpty)
                      Text(order['branch_address'], style: TextStyle(color: muted)),
                    const SizedBox(height: 12),
                  ],
                  if (order['status'] == 'pending_payment' || order['status'] == 'cancelled')
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: (order['status'] == 'cancelled' ? Colors.redAccent : AuraColors.amberGold)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        order['status'] == 'cancelled'
                            ? 'Цуцлагдсан'
                            : 'MDPay төлбөр хүлээгдэж байна',
                        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                      ),
                    )
                  else
                  // Animated 4-stage Order Stepper
                  Row(
                    children: [
                      for (int i = 0; i < _steps.length; i++) ...[
                        Expanded(
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: 26,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i <= _stepIndex(order['status']?.toString() ?? 'received')
                                      ? AuraColors.amberGold
                                      : muted.withValues(alpha: 0.2),
                                ),
                                child: Icon(
                                  i < _stepIndex(order['status']?.toString() ?? 'received')
                                      ? Icons.check_rounded
                                      : Icons.coffee_rounded,
                                  size: 14,
                                  color: i <= _stepIndex(order['status']?.toString() ?? 'received')
                                      ? AuraColors.darkCanvas
                                      : muted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _steps[i].$2,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: i <= _stepIndex(order['status']?.toString() ?? 'received')
                                      ? ink
                                      : muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
      ].animate(interval: 70.ms).fadeIn(duration: 420.ms, curve: Curves.easeOut).slideY(begin: .06, end: 0, duration: 480.ms, curve: Curves.easeOutCubic),
    );
  }
}
