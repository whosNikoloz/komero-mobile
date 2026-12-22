import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/tokens.dart';
import '../l10n_ext.dart';
import 'sheet.dart';

/// The app's one way of choosing from a list.
///
/// Every dropdown used to be its own thing: Material dropdowns in forms, a
/// hand-styled popup for the branch pill, a different one for the reason
/// filter, a bare popup on the dashboard and stock ⋮ menus elsewhere — four
/// looks, three behaviours. Now all of them open the same bottom sheet:
///
///  * [SelectField] — in a form, drawn exactly like a text field.
///  * [SelectPill]  — a compact filter beside a list.
///  * [MoreMenuButton] — the "⋯" actions on a row.
///
/// A sheet rather than a popup: thumb-reachable, never cut off at the screen
/// edge, room for Georgian labels, and a search box once the list is long.
class SelectOption<T> {
  const SelectOption({
    required this.value,
    required this.label,
    this.icon,
    this.subtitle,
    this.trailing,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? subtitle;
  final Widget? trailing;
}

/// Lists longer than this get a search box at the top.
const _searchThreshold = 10;

/// Opens the selection sheet. Returns a [SelectResult] for a pick — whose
/// value may itself be null, e.g. "all branches" — and null when dismissed.
Future<SelectResult<T>?> showSelectSheet<T>(
  BuildContext context, {
  required String title,
  required List<SelectOption<T>> options,
  T? selected,
  bool hasSelection = true,
}) async {
  final picked = await showKomeroSheet<SelectResult<T>>(
    context,
    title: title,
    builder: (_) => _SelectList<T>(
      options: options,
      selected: selected,
      hasSelection: hasSelection,
    ),
  );

  if (picked != null) HapticFeedback.selectionClick();

  return picked;
}

/// Keeps "picked null" and "backed out" apart.
@immutable
class SelectResult<T> {
  const SelectResult(this.value);

  final T value;
}

class _SelectList<T> extends StatefulWidget {
  const _SelectList({
    required this.options,
    required this.selected,
    required this.hasSelection,
  });

  final List<SelectOption<T>> options;
  final T? selected;
  final bool hasSelection;

  @override
  State<_SelectList<T>> createState() => _SelectListState<T>();
}

class _SelectListState<T> extends State<_SelectList<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final needle = _query.trim().toLowerCase();
    final visible = needle.isEmpty
        ? widget.options
        : widget.options
              .where((o) => o.label.toLowerCase().contains(needle))
              .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.options.length > _searchThreshold) ...[
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: l.search,
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final option in visible)
          SelectRow(
            icon: option.icon,
            label: option.label,
            subtitle: option.subtitle,
            trailing: option.trailing,
            selected: widget.hasSelection && option.value == widget.selected,
            onTap: () =>
                Navigator.of(context).pop(SelectResult<T>(option.value)),
          ),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              l.noResults,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.textMuted),
            ),
          ),
      ],
    );
  }
}

/// One row of every selection and action sheet.
class SelectRow extends StatelessWidget {
  const SelectRow({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.subtitle,
    this.trailing,
    this.selected = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final String? subtitle;
  final Widget? trailing;
  final bool selected;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = destructive
        ? c.error
        : selected
        ? c.primary
        : c.text;

    return Material(
      color: selected ? c.primary.withValues(alpha: 0.08) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 20,
                    color: destructive || selected ? color : c.textSecondary,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: color,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: TextStyle(fontSize: 12, color: c.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                if (selected) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.check_rounded, size: 20, color: c.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A choice inside a form. Uses the theme's [InputDecoration], so it lines up
/// with the text fields around it — same height, border, label and focus.
class SelectField<T> extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.sheetTitle,
    this.prefixIcon,
    this.hint,
  });

  final String label;
  final List<SelectOption<T>> options;
  final T? value;

  /// null disables the field.
  final ValueChanged<T>? onChanged;

  final String? sheetTitle;
  final IconData? prefixIcon;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final current = options.where((o) => o.value == value).firstOrNull;
    final enabled = onChanged != null;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: !enabled
          ? null
          : () async {
              final picked = await showSelectSheet<T>(
                context,
                title: sheetTitle ?? label,
                options: options,
                selected: value,
              );

              if (picked != null) onChanged!(picked.value);
            },
      child: InputDecorator(
        isEmpty: current == null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          enabled: enabled,
          prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
          suffixIcon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: enabled ? c.textSecondary : c.textDisabled,
          ),
        ),
        child: current == null
            ? null
            : Text(
                current.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  color: enabled ? c.text : c.textDisabled,
                ),
              ),
      ),
    );
  }
}

/// A compact filter next to a list: icon, the current choice, ▾. Tinted when
/// something other than the resting choice is picked.
class SelectPill<T> extends StatelessWidget {
  const SelectPill({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icon,
    this.active,
    this.showLabel = true,
    this.maxLabelWidth = 140,
    this.expand = false,
  });

  /// Sheet title and tooltip.
  final String title;
  final List<SelectOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final IconData? icon;

  /// Defaults to "the first option is not the one picked" — the first is
  /// the resting choice ("all branches", "all reasons").
  final bool? active;

  /// false: only the icon while resting, the label once [active].
  final bool showLabel;
  final double maxLabelWidth;

  /// Fill the width it is given (the label then ellipsizes in it).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final isActive =
        active ?? (options.isNotEmpty && options.first.value != value);
    final current = options.where((o) => o.value == value).firstOrNull;
    final tint = isActive ? c.primary : c.textSecondary;
    final label = current?.label ?? '';
    final withLabel = (showLabel || isActive) && label.isNotEmpty;

    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: tint,
      ),
    );

    return Tooltip(
      message: title,
      child: Material(
        color: isActive ? c.primary.withValues(alpha: 0.10) : c.surfaceHover,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: isActive ? c.primary : c.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () async {
            final picked = await showSelectSheet<T>(
              context,
              title: title,
              options: options,
              selected: value,
            );

            if (picked != null) onChanged(picked.value);
          },
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (icon != null) Icon(icon, size: 15, color: tint),
                if (withLabel) ...[
                  if (icon != null) const SizedBox(width: 6),
                  if (expand)
                    Expanded(child: text)
                  else
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxLabelWidth),
                      child: text,
                    ),
                ],
                Icon(
                  Icons.expand_more,
                  size: 15,
                  color: isActive ? c.primary : c.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One entry of a [MoreMenuButton].
class MenuAction {
  const MenuAction({
    required this.label,
    required this.onSelected,
    this.icon,
    this.destructive = false,
  });

  final String label;
  final IconData? icon;
  final bool destructive;
  final VoidCallback onSelected;
}

/// The "⋯" on a row: its actions in the same sheet as every selection.
class MoreMenuButton extends StatelessWidget {
  const MoreMenuButton({
    super.key,
    required this.actions,
    this.title,
    this.icon = Icons.more_horiz,
  });

  final List<MenuAction> actions;

  /// Sheet title — usually what the row is (the operator's email, the
  /// promotion's name), so the sheet says what it acts on.
  final String? title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();

    final c = context.c;

    return IconButton(
      icon: Icon(icon, color: c.textMuted),
      tooltip: MaterialLocalizations.of(context).showMenuTooltip,
      onPressed: () async {
              final picked = await showKomeroSheet<MenuAction>(
                context,
                title:
                    title ?? MaterialLocalizations.of(context).showMenuTooltip,
                builder: (sheetContext) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final a in actions)
                      SelectRow(
                        icon: a.icon,
                        label: a.label,
                        destructive: a.destructive,
                        onTap: () => Navigator.of(sheetContext).pop(a),
                      ),
                  ],
                ),
              );

              picked?.onSelected();
            },
    );
  }
}
