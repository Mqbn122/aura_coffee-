import '../network/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../layout/aura_layout.dart';
import '../motion/aura_motion.dart';
import '../state/aura_providers.dart';
import '../theme/aura_theme.dart';
import 'animated_price_text.dart';
import 'aura_image.dart';
import 'branch_picker.dart';
import 'delivery_address_card.dart';
import 'mdpay_payment_sheet.dart';
import 'sliding_toggle.dart';

void showCartDrawerSheet(BuildContext context) {
  if (AuraLayout.isWide(context)) {
    // A website opens its cart from the side.
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Сагс хаах',
      barrierColor: Colors.black.withValues(alpha: 0.5),
      transitionDuration: AuraMotion.of(context, AuraMotion.pageBack),
      pageBuilder: (_, __, ___) => const Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: 480,
          height: double.infinity,
          child: _CartDrawerSheet(drawer: true),
        ),
      ),
      transitionBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
            CurvedAnimation(
                parent: animation,
                curve: AuraMotion.enter,
                reverseCurve: Curves.easeInCubic)),
        child: child,
      ),
    );
    return;
  }
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: AnimationStyle(
      duration: AuraMotion.of(context, AuraMotion.pageBack),
      reverseDuration:
          AuraMotion.of(context, const Duration(milliseconds: 260)),
      curve: AuraMotion.enter,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (_) => const _CartDrawerSheet(),
  );
}

class _CartDrawerSheet extends ConsumerStatefulWidget {
  const _CartDrawerSheet({this.drawer = false});

  /// Full-height side panel instead of a bottom sheet.
  final bool drawer;

  @override
  ConsumerState<_CartDrawerSheet> createState() => _CartDrawerSheetState();
}

class _CartDrawerSheetState extends ConsumerState<_CartDrawerSheet> {
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  int? _selectedAddressId;
  bool _submitting = false;

  /// Rows on screen, including ones still collapsing after removal.
  final _rows = <String, CartItemModel>{};

  @override
  void dispose() {
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitOrder(int? branchId) async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) return;

    final orderType = ref.read(orderTypeProvider);
    if (ref.read(userProfileProvider) == null) {
      ref.read(navIndexProvider.notifier).state = 3;
      Navigator.pop(context);
      return;
    }
    if (branchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(orderType == 'pickup'
              ? 'Очиж авах салбараа сонгоно уу.'
              : 'Идэвхтэй салбар олдсонгүй.')));
      return;
    }
    final scope = ProviderScope.containerOf(context, listen: false);
    final api = ref.read(apiClientProvider);
    setState(() => _submitting = true);
    Map<String, dynamic> order;
    try {
      order = await api.createOrder(
        paymentMethod: 'MDPay',
        branchId: branchId,
        orderType: orderType,
        deliveryAddressId: orderType == 'delivery' ? _selectedAddressId : null,
        deliveryAddress: orderType == 'delivery' && _selectedAddressId == null
            ? _addressCtrl.text.trim()
            : '',
        deliveryPhone: orderType == 'delivery' && _selectedAddressId == null
            ? _phoneCtrl.text.trim()
            : '',
        items: cart
            .map((c) => {
                  'variant_id': c.variantId,
                  'quantity': c.quantity,
                  'options': c.rawOptions,
                })
            .toList(),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(apiErrorMessage(
                  e, 'Захиалгыг хадгалж чадсангүй. Дахин оролдоно уу.'))),
        );
      return;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }

    if (!mounted) return;
    final result = await showMdpayPaymentDialog(context, api: api, order: order);
    scope.invalidate(ordersProvider);
    if (result == 'cancelled') {
      // Keep the cart so the customer can try again.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Төлбөр цуцлагдсан тул захиалга бүртгэгдсэнгүй.')));
      }
      return;
    }
    final message = result == 'paid'
        ? 'Төлбөр амжилттай! Таны захиалга баталгаажлаа.'
        : 'Захиалга төлбөр хүлээж байна.';

    scope.invalidate(ordersProvider);
    scope.read(cartProvider.notifier).clear();
    if (mounted) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      scope.read(navIndexProvider.notifier).state = 2; // Switch to Orders tab
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final addresses = ref.watch(addressListProvider);
    final cart = ref.watch(cartProvider);
    final inCart = {for (final i in cart) i.cartKey};
    for (final item in cart) {
      _rows[item.cartKey] = item;
    }
    final orderType = ref.watch(orderTypeProvider);
    final dashboard = ref.watch(dashboardHomeProvider);
    final branches = (dashboard.valueOrNull?['branches'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final selectedId = ref.watch(selectedBranchIdProvider);
    final branch = branches.where((b) => b['id'] == selectedId).firstOrNull;
    final fulfillmentBranch =
        orderType == 'pickup' ? branch : branches.firstOrNull;
    final branchId = fulfillmentBranch?['id'] as int?;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AuraColors.darkCanvas : AuraColors.lightCanvas;
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;

    final subtotal = cart.fold<int>(0, (s, i) => s + i.unitPrice * i.quantity);
    final deliveryFee = (orderType == 'delivery' &&
            subtotal > 0 &&
            subtotal < kFreeDeliveryThresholdMnt)
        ? kDeliveryFeeMnt
        : 0;
    final total = subtotal + deliveryFee;

    Widget panel(ScrollController? ctrl) => Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: widget.drawer
                ? const BorderRadius.horizontal(left: Radius.circular(32))
                : const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(
                color: AuraColors.caramelAccent.withValues(alpha: 0.16)),
          ),
          child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  SizedBox(height: widget.drawer ? 16 : 10),
                  if (!widget.drawer)
                    Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Таны сагс',
                            style: GoogleFonts.playfairDisplay(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                color: ink)),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(Icons.close_rounded, color: ink),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: cart.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.shopping_bag_outlined,
                                    size: 46, color: muted),
                                const SizedBox(height: 10),
                                Text('Таны сагс хоосон байна',
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: ink)),
                              ],
                            ),
                          )
                        : ListView(
                            controller: ctrl,
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                            children: [
                              // Order Type Toggle
                              SlidingToggle(
                                options: const [
                                  ('pickup', 'Очиж авах'),
                                  ('delivery', 'Хүргэлт'),
                                ],
                                value: orderType,
                                onChanged: (v) => ref
                                    .read(orderTypeProvider.notifier)
                                    .state = v,
                              ),
                              const SizedBox(height: 14),

                              SmoothHeight(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (orderType == 'pickup') ...[
                                      Text('Очиж авах салбар',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium),
                                      const SizedBox(height: 8),
                                      if (branches.isNotEmpty)
                                        BranchSelectorCard(
                                          branches: branches,
                                          selected: branch,
                                          enabled: !_submitting,
                                          onChanged: (id) => ref
                                              .read(selectedBranchIdProvider
                                                  .notifier)
                                              .state = id,
                                        )
                                      else if (dashboard.hasError)
                                        TextButton(
                                            onPressed: () => ref.invalidate(
                                                dashboardHomeProvider),
                                            child: const Text(
                                                'Салбаруудыг дахин ачаалах'))
                                      else if (!dashboard.hasValue)
                                        const LinearProgressIndicator()
                                      else
                                        const Text(
                                            'Одоогоор очиж авах салбар байхгүй байна.'),
                                      const SizedBox(height: 14),
                                    ],
                                    if (orderType == 'delivery') ...[
                                      Text('Хүргүүлэх хаяг',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium),
                                      const SizedBox(height: 10),
                                      if (addresses.hasError)
                                        TextButton(
                                            onPressed: () => ref.invalidate(
                                                addressListProvider),
                                            child: const Text(
                                                'Хадгалсан хаягаа дахин ачаалах'))
                                      else if (!addresses.hasValue)
                                        const LinearProgressIndicator()
                                      else
                                        for (final a in addresses.requireValue)
                                          DeliveryAddressCard(
                                              address: a,
                                              selected:
                                                  _selectedAddressId == a['id'],
                                              onSelect: () => setState(() =>
                                                  _selectedAddressId =
                                                      a['id'] as int)),
                                      if (addresses.valueOrNull?.isNotEmpty ==
                                              true ||
                                          _selectedAddressId != null)
                                        ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            leading: const Icon(Icons
                                                .edit_location_alt_outlined),
                                            trailing: Icon(_selectedAddressId ==
                                                    null
                                                ? Icons.check_circle_rounded
                                                : Icons.radio_button_unchecked),
                                            title:
                                                const Text('Өөр хаяг оруулах'),
                                            onTap: () => setState(() =>
                                                _selectedAddressId = null)),
                                      if (_selectedAddressId == null) ...[
                                        TextField(
                                          controller: _addressCtrl,
                                          decoration: const InputDecoration(
                                            hintText:
                                                'Хүргэлтийн хаяг (жишээ: СБД, 1-р хороо...)',
                                            prefixIcon: Icon(
                                                Icons.location_on_outlined,
                                                size: 18),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        TextField(
                                          controller: _phoneCtrl,
                                          keyboardType: TextInputType.phone,
                                          decoration: const InputDecoration(
                                            hintText: 'Холбогдох утасны дугаар',
                                            prefixIcon: Icon(
                                                Icons.phone_outlined,
                                                size: 18),
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                      ],
                                    ],
                                  ],
                                ),
                              ),

                              for (final item in _rows.values.toList())
                                Presence(
                                    key: ValueKey('cart-${item.cartKey}'),
                                    present: inCart.contains(item.cartKey),
                                    onGone: () => setState(
                                        () => _rows.remove(item.cartKey)),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: surface,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: AuraColors.caramelAccent
                                              .withValues(alpha: 0.14),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            child: AuraImage(
                                                url: item.imageUrl,
                                                width: 58,
                                                height: 58),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(item.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: ink)),
                                                if (item
                                                    .optionsSummary.isNotEmpty)
                                                  Text(item.optionsSummary,
                                                      maxLines: 3,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                          fontSize: 11,
                                                          color: muted)),
                                                const SizedBox(height: 4),
                                                AnimatedPriceText(
                                                  amount: item.unitPrice *
                                                      item.quantity,
                                                  style: const TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: AuraColors.amberGold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Row(
                                            children: [
                                              IconButton(
                                                onPressed: () {
                                                  HapticFeedback
                                                      .selectionClick();
                                                  ref
                                                      .read(
                                                          cartProvider.notifier)
                                                      .updateQty(
                                                          item.cartKey, -1);
                                                },
                                                icon: const Icon(
                                                    Icons
                                                        .remove_circle_outline_rounded,
                                                    size: 22),
                                              ),
                                              SpringPop(
                                                trigger: item.quantity,
                                                amount: 0.5,
                                                child: Text('${item.quantity}',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: ink)),
                                              ),
                                              IconButton(
                                                onPressed: () {
                                                  HapticFeedback
                                                      .selectionClick();
                                                  ref
                                                      .read(
                                                          cartProvider.notifier)
                                                      .updateQty(
                                                          item.cartKey, 1);
                                                },
                                                icon: const Icon(
                                                    Icons
                                                        .add_circle_outline_rounded,
                                                    size: 22),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    )),
                            ],
                          ),
                  ),
                  if (cart.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      decoration: BoxDecoration(
                        color: surface,
                        border: Border(
                          top: BorderSide(
                              color: AuraColors.caramelAccent
                                  .withValues(alpha: 0.16)),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Нийт төлөх дүн',
                                  style: TextStyle(fontSize: 14, color: muted)),
                              AnimatedPriceText(
                                amount: total,
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: ink),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _submitting
                                ? null
                                : () => _submitOrder(branchId),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AuraColors.amberGold,
                              foregroundColor: AuraColors.darkCanvas,
                              minimumSize: const Size.fromHeight(50),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999)),
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Text(
                                    ref.watch(userProfileProvider) == null
                                        ? 'Нэвтэрч захиалах'
                                        : 'MDPay-ээр төлөх',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14)),
                          ),
                        ],
                      ),
                    ),
                ],
              )),
        );

    if (widget.drawer) return panel(null);
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      maxChildSize: 0.94,
      minChildSize: 0.5,
      builder: (_, ctrl) => panel(ctrl),
    );
  }
}
