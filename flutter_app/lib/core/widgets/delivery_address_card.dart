import 'package:flutter/material.dart';
import '../theme/aura_theme.dart';

class DeliveryAddressCard extends StatelessWidget {
  const DeliveryAddressCard(
      {super.key,
      required this.address,
      this.selected = false,
      this.onSelect,
      this.onEdit,
      this.onDelete});
  final Map<String, dynamic> address;
  final bool selected;
  final VoidCallback? onSelect, onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? AuraColors.amberGold : AuraColors.warmRoast;
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
            color: selected ? accent : accent.withValues(alpha: .23),
            width: selected ? 1.6 : 1));
    final instructions = address['instructions']?.toString().trim() ?? '';
    return Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Material(
            color: selected
                ? Color.alphaBlend(
                    accent.withValues(alpha: .12), theme.colorScheme.surface)
                : dark
                    ? const Color(0xff2b1e16)
                    : const Color(0xfffffaf3),
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onSelect,
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          CircleAvatar(
                              radius: 16,
                              backgroundColor: accent.withValues(alpha: .13),
                              child: Icon(Icons.location_on_outlined,
                                  size: 19, color: accent)),
                          const SizedBox(width: 9),
                          Expanded(
                              child: Text(address['label'],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16))),
                          if (onSelect != null)
                            Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked,
                                color: selected ? accent : theme.hintColor,
                                size: 21),
                        ]),
                        const SizedBox(height: 10),
                        Text(address['address']),
                        if (instructions.isNotEmpty)
                          Text(instructions, style: theme.textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Row(children: [
                          Icon(Icons.phone_outlined, size: 14, color: accent),
                          const SizedBox(width: 6),
                          Expanded(child: Text(address['phone']))
                        ]),
                        if (onEdit != null || onDelete != null) ...[
                          const Divider(height: 18),
                          Wrap(spacing: 8, children: [
                            TextButton.icon(
                                onPressed: onEdit,
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: const Text('Засах')),
                            TextButton.icon(
                                onPressed: onDelete,
                                style: TextButton.styleFrom(
                                    foregroundColor: theme.colorScheme.error),
                                icon:
                                    const Icon(Icons.delete_outline, size: 17),
                                label: const Text('Устгах')),
                          ]),
                        ],
                      ])),
            )));
  }
}
