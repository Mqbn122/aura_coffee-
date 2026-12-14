import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../network/api_client.dart';
import '../theme/aura_theme.dart';

/// Shows the MDPay QR for [order] and waits for payment.
/// Returns 'paid', 'cancelled', or null (closed while still unpaid).
Future<String?> showMdpayPaymentDialog(
  BuildContext context, {
  required AuraApiClient api,
  required Map<String, dynamic> order,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _MdpayPaymentDialog(api: api, order: order),
  );
}

class _MdpayPaymentDialog extends StatefulWidget {
  const _MdpayPaymentDialog({required this.api, required this.order});

  final AuraApiClient api;
  final Map<String, dynamic> order;

  @override
  State<_MdpayPaymentDialog> createState() => _MdpayPaymentDialogState();
}

class _MdpayPaymentDialogState extends State<_MdpayPaymentDialog> {
  Timer? _timer;
  bool _checking = false;
  bool _cancelling = false;
  String? _error;

  int get _orderId => widget.order['id'] as int;
  String get _payUrl => widget.order['mdpay_pay_url']?.toString() ?? '';

  /// MDPay Merchant API-ийн `qr_code` ("data:image/png;base64,...") → зургийн bytes.
  late final Uint8List? _qrBytes = () {
    final raw = widget.order['mdpay_qr_code']?.toString() ?? '';
    final comma = raw.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(raw.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check({bool manual = false}) async {
    if (_checking || _cancelling) return;
    setState(() => _checking = manual);
    try {
      final order = await widget.api.checkPayment(_orderId);
      if (!mounted) return;
      final status = order['status']?.toString();
      if (status == 'pending_payment') {
        if (manual) _error = 'Төлбөр хараахан ирээгүй байна.';
      } else {
        _timer?.cancel();
        Navigator.pop(context, status == 'cancelled' ? 'cancelled' : 'paid');
        return;
      }
    } catch (e) {
      if (manual) _error = apiErrorMessage(e, 'Төлбөр шалгаж чадсангүй.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _openPayPage() async {
    final uri = Uri.parse(_payUrl);
    var opened = false;
    try {
      opened = await launchUrl(uri, webOnlyWindowName: '_blank');
    } catch (_) {
      // Plugin missing (app not fully restarted) or no browser available.
    }
    if (opened || !mounted) return;
    await Clipboard.setData(ClipboardData(text: _payUrl));
    if (mounted) {
      setState(() => _error =
          'Хуудас нээгдсэнгүй. Линкийг хуулсан тул хөтөч дээрээ буулгаж нээнэ үү.');
    }
  }

  Future<void> _cancel() async {
    setState(() {
      _cancelling = true;
      _error = null;
    });
    try {
      await widget.api.cancelPayment(_orderId);
      _timer?.cancel();
      if (mounted) Navigator.pop(context, 'cancelled');
    } catch (e) {
      if (mounted) {
        setState(() {
          _cancelling = false;
          _error = apiErrorMessage(e, 'Цуцалж чадсангүй.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final amount = NumberFormat('#,###', 'en_US')
        .format(widget.order['total_amount'] ?? 0);

    return AlertDialog(
      backgroundColor: isDark ? AuraColors.darkCanvas : AuraColors.lightCanvas,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('MDPay-ээр төлөх',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 4),
              Text('$amount ₮',
                  style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: AuraColors.amberGold)),
              const SizedBox(height: 16),
              if (_qrBytes != null || _payUrl.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  // MDPay-ийн өгсөн QR зургийг шууд харуулна; байхгүй бол линкээс зурна.
                  child: _qrBytes != null
                      ? Image.memory(_qrBytes, width: 200, height: 200)
                      : QrImageView(data: _payUrl, size: 200),
                ),
              const SizedBox(height: 12),
              Text(
                'QR кодыг утсаараа уншуулж эсвэл доорх товчоор MDPay руу орж '
                'нэхэмжлэл #${widget.order['mdpay_invoice_id']}-г төлнө үү.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: muted),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: muted)),
                  const SizedBox(width: 8),
                  Text('Төлбөр хүлээж байна…',
                      style: TextStyle(fontSize: 12, color: muted)),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _payUrl.isEmpty
                    ? null
                    : _openPayPage,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('MDPay нээж төлөх',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AuraColors.amberGold,
                  foregroundColor: AuraColors.darkCanvas,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: _cancelling ? null : _cancel,
                      child: Text(_cancelling ? 'Цуцалж байна…' : 'Цуцлах',
                          style: TextStyle(color: muted)),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: _checking ? null : () => _check(manual: true),
                      child: Text(_checking ? 'Шалгаж байна…' : 'Төлсөн',
                          style: TextStyle(
                              color: ink, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: _payUrl)),
                child: Text('Линк хуулах',
                    style: TextStyle(fontSize: 12, color: muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
