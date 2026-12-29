import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../core/theme/tokens.dart';
import '../l10n_ext.dart';
import '../models/product.dart' show DiscountRange;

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
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Icon(icon, size: 22, color: isSet ? c.primary : c.textMuted),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  // Smaller rather than a last letter on a second line.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: c.text,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: Text(
                    value ?? l.noneSelected,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isSet ? FontWeight.w600 : FontWeight.w400,
                      color: isSet ? c.primary : c.textMuted,
                    ),
                  ),
                ),
                Icon(
                  isOpen ? LucideIcons.chevron_up : LucideIcons.chevron_down,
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

/// How much off: from a percent, up to a percent, or both. The usual steps are
/// one tap each and anything else is typed. The group both the products and
/// the stock filter use.
class DiscountFilterRow extends StatefulWidget {
  const DiscountFilterRow({
    super.key,
    required this.range,
    required this.isOpen,
    required this.onTap,
    required this.onChanged,
  });

  /// Null for any price.
  final DiscountRange? range;
  final bool isOpen;
  final VoidCallback onTap;
  final ValueChanged<DiscountRange?> onChanged;

  @override
  State<DiscountFilterRow> createState() => _DiscountFilterRowState();
}

class _DiscountFilterRowState extends State<DiscountFilterRow> {
  late final _min = TextEditingController(text: '${widget.range?.min ?? ''}');
  late final _max = TextEditingController(text: '${widget.range?.max ?? ''}');

  /// 0 is what an empty box already says.
  static int? _parse(String text) {
    final percent = int.tryParse(text);

    return percent == null || percent < 1 ? null : percent;
  }

  void _changed() =>
      widget.onChanged(DiscountRange.of(_parse(_min.text), _parse(_max.text)));

  @override
  void didUpdateWidget(DiscountFilterRow old) {
    super.didUpdateWidget(old);

    // "Clear all" empties it from outside the boxes.
    if (widget.range == null && old.range != null) {
      if (_parse(_min.text) != null) _min.clear();
      if (_parse(_max.text) != null) _max.clear();
    }
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  /// One end of the range: its box, and the usual steps under it.
  Widget _end(
    TextEditingController controller,
    String label,
    String Function(int step) stepLabel,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(2),
        ],
        decoration: InputDecoration(labelText: label, suffixText: '%'),
        onChanged: (_) => _changed(),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final step in const [10, 20, 30, 50])
            FilterChip(
              label: Text(stepLabel(step)),
              selected: _parse(controller.text) == step,
              showCheckmark: false,
              onSelected: (on) {
                controller.text = on ? '$step' : '';
                _changed();
              },
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return FilterRow(
      icon: LucideIcons.percent,
      label: l.discount,
      value: widget.range?.toString(),
      isOpen: widget.isOpen,
      onTap: widget.onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _end(_min, l.priceMin, (step) => '>= $step%')),
          const SizedBox(width: 12),
          Expanded(child: _end(_max, l.priceMax, (step) => '<= $step%')),
        ],
      ),
    );
  }
}
