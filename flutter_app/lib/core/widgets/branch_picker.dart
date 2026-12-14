import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/aura_theme.dart';

/// Returns true if the branch is open right now, based on "HH:mm" strings.
bool isBranchOpenNow(Map<String, dynamic> b) {
  int? parse(Object? v) {
    final s = v?.toString() ?? '';
    final p = s.split(':');
    if (p.length < 2) return null;
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    return (h == null || m == null) ? null : h * 60 + m;
  }

  final open = parse(b['opening_time']), close = parse(b['closing_time']);
  if (open == null || close == null) return true;
  final now = TimeOfDay.now();
  final t = now.hour * 60 + now.minute;
  return close > open ? (t >= open && t < close) : (t >= open || t < close);
}

String _hhmm(Object? v) {
  final s = v?.toString() ?? '';
  return s.length >= 5 ? s.substring(0, 5) : s;
}

/// Tappable card showing the selected branch; opens [showBranchPickerSheet].
class BranchSelectorCard extends StatelessWidget {
  const BranchSelectorCard({
    super.key,
    required this.branches,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final List<Map<String, dynamic>> branches;
  final Map<String, dynamic>? selected;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final b = selected;

    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: !enabled
            ? null
            : () async {
                final id = await showBranchPickerSheet(context,
                    branches: branches, selectedId: b?['id'] as int?);
                if (id != null) onChanged(id);
              },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: AuraColors.amberGold
                    .withValues(alpha: b == null ? 0.25 : 0.45)),
          ),
          child: Row(
            children: [
              _StoreBadge(active: b != null),
              const SizedBox(width: 12),
              Expanded(
                child: b == null
                    ? Text('Салбараа сонгох',
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: muted))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Flexible(
                              child: Text(b['name'] ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: ink)),
                            ),
                            const SizedBox(width: 8),
                            _OpenPill(open: isBranchOpenNow(b)),
                          ]),
                          const SizedBox(height: 3),
                          Text(b['address'] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted)),
                          const SizedBox(height: 2),
                          Row(children: [
                            Icon(Icons.schedule_rounded,
                                size: 12, color: muted),
                            const SizedBox(width: 4),
                            Text(
                                '${_hhmm(b['opening_time'])} – ${_hhmm(b['closing_time'])}',
                                style:
                                    TextStyle(fontSize: 11.5, color: muted)),
                          ]),
                        ],
                      ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AuraColors.amberGold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(b == null ? 'Сонгох' : 'Солих',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AuraColors.amberGold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<int?> showBranchPickerSheet(
  BuildContext context, {
  required List<Map<String, dynamic>> branches,
  int? selectedId,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _BranchPickerSheet(branches: branches, selectedId: selectedId),
  );
}

class _BranchPickerSheet extends StatefulWidget {
  const _BranchPickerSheet({required this.branches, this.selectedId});
  final List<Map<String, dynamic>> branches;
  final int? selectedId;

  @override
  State<_BranchPickerSheet> createState() => _BranchPickerSheetState();
}

class _BranchPickerSheetState extends State<_BranchPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AuraColors.darkCanvas : AuraColors.lightCanvas;
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;

    final q = _query.trim().toLowerCase();
    final list = widget.branches.where((b) {
      if (q.isEmpty) return true;
      return '${b['name']} ${b['address']}'.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
              color: AuraColors.caramelAccent.withValues(alpha: 0.16)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Салбар сонгох',
                            style: GoogleFonts.playfairDisplay(
                                fontSize: 21,
                                fontWeight: FontWeight.w600,
                                color: ink)),
                        const SizedBox(height: 2),
                        Text('${widget.branches.length} салбараас очиж авах',
                            style: TextStyle(fontSize: 12, color: muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: ink),
                  ),
                ],
              ),
            ),
            if (widget.branches.length > 4)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: TextStyle(color: ink, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Салбар хайх',
                    hintStyle: TextStyle(color: muted),
                    prefixIcon:
                        Icon(Icons.search_rounded, size: 20, color: muted),
                    filled: true,
                    fillColor: surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(
                          color:
                              AuraColors.caramelAccent.withValues(alpha: 0.18)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(
                          color:
                              AuraColors.caramelAccent.withValues(alpha: 0.18)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide:
                          const BorderSide(color: AuraColors.amberGold),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Text('Салбар олдсонгүй',
                          style: TextStyle(color: muted)))
                  : ListView.separated(
                      controller: ctrl,
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final b = list[i];
                        final sel = b['id'] == widget.selectedId;
                        return _BranchTile(
                          branch: b,
                          selected: sel,
                          surface: surface,
                          ink: ink,
                          muted: muted,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.pop(context, b['id'] as int);
                          },
                        )
                            .animate(delay: (i * 45).ms)
                            .fadeIn(duration: 300.ms)
                            .slideY(begin: .2, end: 0, duration: 380.ms, curve: Curves.easeOutCubic);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BranchTile extends StatelessWidget {
  const _BranchTile({
    required this.branch,
    required this.selected,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.onTap,
  });

  final Map<String, dynamic> branch;
  final bool selected;
  final Color surface, ink, muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = branch;
    final open = isBranchOpenNow(b);
    return Material(
      color: selected
          ? AuraColors.amberGold.withValues(alpha: 0.10)
          : surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              width: selected ? 1.6 : 1,
              color: selected
                  ? AuraColors.amberGold
                  : AuraColors.caramelAccent.withValues(alpha: 0.14),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StoreBadge(active: selected),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b['name'] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: ink)),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(Icons.location_on_outlined,
                              size: 13, color: muted),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(b['address'] ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12, height: 1.3, color: muted)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _OpenPill(open: open),
                        _MetaChip(
                            icon: Icons.schedule_rounded,
                            text:
                                '${_hhmm(b['opening_time'])} – ${_hhmm(b['closing_time'])}',
                            muted: muted),
                        if ((b['phone'] ?? '').toString().isNotEmpty)
                          _MetaChip(
                              icon: Icons.call_outlined,
                              text: b['phone'].toString(),
                              muted: muted),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: selected
                    ? const Icon(Icons.check_circle_rounded,
                        key: ValueKey(1), color: AuraColors.amberGold, size: 24)
                    : Icon(Icons.radio_button_unchecked_rounded,
                        key: const ValueKey(0),
                        color: muted.withValues(alpha: 0.5),
                        size: 24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreBadge extends StatelessWidget {
  const _StoreBadge({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        gradient: active
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AuraColors.caramelAccent, AuraColors.warmRoast],
              )
            : null,
        color: active ? null : AuraColors.amberGold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(Icons.storefront_rounded,
          size: 21,
          color: active ? AuraColors.darkCanvas : AuraColors.amberGold),
    );
  }
}

class _OpenPill extends StatelessWidget {
  const _OpenPill({required this.open});
  final bool open;

  @override
  Widget build(BuildContext context) {
    final c = open ? const Color(0xFF4CAF7A) : const Color(0xFFD9645A);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(open ? 'Нээлттэй' : 'Хаалттай',
            style: TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w800, color: c)),
      ]),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip(
      {required this.icon, required this.text, required this.muted});
  final IconData icon;
  final String text;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 12.5, color: muted),
      const SizedBox(width: 4),
      Text(text, style: TextStyle(fontSize: 11.5, color: muted)),
    ]);
  }
}
