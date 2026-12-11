import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import '../l10n_ext.dart';

/// One collapsed group in a filter sheet: what it is filtering by on the
/// right, the controls underneath once it is open.
///
/// Filter sheets used to lay every group out at once, which on a phone meant
/// the first long group (sixty category chips, nine order statuses) buried
/// the rest. Collapsed, the whole sheet is a handful of lines that each say
/// what they are doing, and only the group being changed takes any room.
class FilterRow extends StatelessWidget {
  const FilterRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.isOpen,
    required this.onTap,
    required this.child,
  });

  final IconData icon;
  final String label;

  /// What this group is filtering by, or null for "anything".
  final String? value;

  final bool isOpen;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final isSet = value != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 19, color: isSet ? c.primary : c.textMuted),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: c.text,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value ?? l.noneSelected,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSet ? FontWeight.w600 : FontWeight.w400,
                      color: isSet ? c.primary : c.textMuted,
                    ),
                  ),
                ),
                Icon(
                  isOpen ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: c.textMuted,
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 180),
          crossFadeState:
              isOpen ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          firstChild: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: child,
          ),
          secondChild: const SizedBox(width: double.infinity),
        ),
        Divider(height: 1, color: c.border),
      ],
    );
  }
}
