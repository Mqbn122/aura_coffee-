import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/network/api_client.dart';
import '../../core/state/aura_providers.dart';
import '../../core/theme/aura_theme.dart';

/// Бүх хэрэглэгчийн захиалга. 5 секунд тутам шинэчлэгдэнэ.
final adminOrdersProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  Timer? refresh;
  var disposed = false;
  ref.onDispose(() {
    disposed = true;
    refresh?.cancel();
  });
  try {
    return await ref.read(apiClientProvider).fetchAllOrders();
  } finally {
    if (!disposed) refresh = Timer(const Duration(seconds: 5), ref.invalidateSelf);
  }
});

/// Зөвхөн "manage_orders" эрхтэй (эсвэл superuser) хэрэглэгчид харагдана.
/// Алхам дээр дарж захиалгын төлвийг урагшлуулж / ухрааж болно.
class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  static const _steps = [
    ('received', 'Хүлээн авсан'),
    ('confirmed', 'Баталгаажсан'),
    ('preparing', 'Бэлтгэж байна'),
    ('ready', 'Бэлэн болсон'),
  ];
  static const _active = {'received', 'confirmed', 'preparing', 'ready'};

  bool _onlyActive = true;
  final _busy = <int>{};
  /// Сервер хариу өгөхөөс өмнө шинэ төлвийг шууд харуулна.
  final _pending = <int, String>{};

  int _stepIndex(String status) => switch (status) {
        'confirmed' => 1,
        'preparing' => 2,
        'ready' || 'completed' => 3,
        _ => 0,
      };

  Future<void> _setStatus(Map<String, dynamic> order, String status) async {
    final id = (order['id'] as num).toInt();
    if (_busy.contains(id) || order['status'] == status) return;
    setState(() {
      _busy.add(id);
      _pending[id] = status;
    });
    try {
      await ref.read(apiClientProvider).setOrderStatus(id, status);
      ref.invalidate(adminOrdersProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(apiErrorMessage(e, 'Төлөв сольж чадсангүй.'))));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy.remove(id);
          _pending.remove(id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;
    final result = ref.watch(adminOrdersProvider);

    Widget body;
    if (!result.hasValue && !result.hasError) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!result.hasValue) {
      body = Center(
          child: TextButton(
              onPressed: () => ref.invalidate(adminOrdersProvider),
              child: Text(apiErrorMessage(result.error!, 'Ачаалж чадсангүй. Дахин оролдох'))));
    } else {
      final all = result.requireValue;
      final orders = _onlyActive
          ? all.where((o) => _active.contains(_pending[o['id']] ?? o['status'])).toList()
          : all;
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Row(children: [
            ChoiceChip(
                label: Text('Идэвхтэй (${all.where((o) => _active.contains(o['status'])).length})'),
                selected: _onlyActive,
                onSelected: (_) => setState(() => _onlyActive = true)),
            const SizedBox(width: 8),
            ChoiceChip(
                label: Text('Бүгд (${all.length})'),
                selected: !_onlyActive,
                onSelected: (_) => setState(() => _onlyActive = false)),
          ]),
          const SizedBox(height: 14),
          if (orders.isEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Text('Захиалга алга байна', textAlign: TextAlign.center, style: TextStyle(color: muted))),
          for (final order in orders) _card(order, ink, muted, surface, isDark),
        ],
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AuraColors.darkCanvas : AuraColors.lightCanvas,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        title: Text('Захиалга удирдах',
            style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600, color: ink)),
      ),
      body: body,
    );
  }

  Widget _card(Map<String, dynamic> order, Color ink, Color muted, Color surface, bool isDark) {
    final id = (order['id'] as num).toInt();
    final status = _pending[id] ?? order['status']?.toString() ?? 'received';
    final busy = _busy.contains(id);
    final created = DateTime.tryParse('${order['created_at']}')?.toLocal();
    final items = (order['items'] as List? ?? const []);
    final where = order['order_type'] == 'delivery'
        ? 'Хүргэлт · ${order['delivery_address']}'
        : 'Очиж авах · ${order['branch_name']}';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: isDark
                ? AuraColors.caramelAccent.withValues(alpha: 0.18)
                : AuraColors.darkInk.withValues(alpha: 0.08)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text('${order['order_number']}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink))),
          Text(formatMNT((order['total_amount'] as num?) ?? 0),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AuraColors.amberGold)),
        ]),
        const SizedBox(height: 4),
        Text(
          [
            if (created != null) DateFormat('MM/dd HH:mm').format(created),
            '${order['payment_method']}',
          ].join(' · '),
          style: TextStyle(fontSize: 12, color: muted),
        ),
        const SizedBox(height: 12),
        // Хэн захиалсан
        Row(children: [
          const Icon(Icons.person_outline, size: 18, color: AuraColors.amberGold),
          const SizedBox(width: 6),
          Expanded(
              child: Text('${order['customer_name']} · ${order['customer_phone']}',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 4),
        Text(where, style: TextStyle(color: muted, fontSize: 13)),
        Divider(height: 22, color: muted.withValues(alpha: 0.2)),
        // Юу захиалсан
        for (final item in items) _itemRow(item as Map, ink, muted),
        const SizedBox(height: 10),
        if (status == 'pending_payment' || status == 'cancelled')
          _banner(status == 'cancelled' ? 'Цуцлагдсан' : 'MDPay төлбөр хүлээгдэж байна',
              status == 'cancelled' ? Colors.redAccent : AuraColors.amberGold, ink)
        else ...[
          Opacity(
            opacity: busy ? 0.55 : 1,
            child: Row(children: [
              for (int i = 0; i < _steps.length; i++)
                Expanded(child: _step(order, i, _stepIndex(status), ink, muted)),
            ]),
          ),
          if (status == 'completed') ...[
            const SizedBox(height: 10),
            _banner('Дууссан (хэрэглэгч авсан)', Colors.green, ink),
          ],
        ],
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (status == 'ready')
            TextButton.icon(
                onPressed: busy ? null : () => _setStatus(order, 'completed'),
                icon: const Icon(Icons.done_all, size: 18),
                label: const Text('Хүлээлгэн өгсөн')),
          if (_active.contains(status))
            TextButton.icon(
                onPressed: busy ? null : () => _confirmCancel(order),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                icon: const Icon(Icons.close, size: 18),
                label: const Text('Цуцлах')),
        ]),
      ]),
    );
  }

  Widget _itemRow(Map item, Color ink, Color muted) {
    final options = (item['selected_options'] is Map ? item['selected_options'] as Map : const {})
        .values
        .where((v) => v is String && v.isNotEmpty)
        .join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${item['quantity'] ?? 1} × ${item['product_name_snapshot'] ?? ''}',
                style: TextStyle(color: ink, fontWeight: FontWeight.w600)),
            if (options.isNotEmpty) Text(options, style: TextStyle(color: muted, fontSize: 12)),
          ]),
        ),
        Text(formatMNT(num.tryParse('${item['subtotal']}') ?? 0),
            style: TextStyle(color: muted, fontSize: 13)),
      ]),
    );
  }

  Widget _step(Map<String, dynamic> order, int i, int current, Color ink, Color muted) {
    final reached = i <= current;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _setStatus(order, _steps[i].$1),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: reached ? AuraColors.amberGold : muted.withValues(alpha: 0.2)),
            child: Icon(i < current ? Icons.check_rounded : Icons.coffee_rounded,
                size: 16, color: reached ? AuraColors.darkCanvas : muted),
          ),
          const SizedBox(height: 6),
          Text(_steps[i].$2,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: reached ? ink : muted)),
        ]),
      ),
    );
  }

  Widget _banner(String text, Color color, Color ink) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
        child: Text(text, style: TextStyle(color: ink, fontWeight: FontWeight.w700)),
      );

  Future<void> _confirmCancel(Map<String, dynamic> order) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Захиалга цуцлах уу?'),
        content: Text('${order['order_number']} · ${order['customer_name']}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Үгүй')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Цуцлах')),
        ],
      ),
    );
    if (ok == true) await _setStatus(order, 'cancelled');
  }
}
