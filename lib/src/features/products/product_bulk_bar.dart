import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/product.dart';
import '../../widgets/editor.dart';
import '../../widgets/sheet.dart';
import '../dashboard/sales_export.dart' show escapeCsvField;

/// What the operator has ticked, by product id. The whole product is kept,
/// not just the id, because Export writes the rows it already has rather than
/// fetching them again, and because a row can scroll out of the list without
/// leaving the selection.
///
/// autoDispose for the same reason the filter is: the next store's catalog
/// shares none of these ids.
final productSelectionProvider =
    StateProvider.autoDispose<Map<String, Product>>((_) => const {});

extension ProductSelection on WidgetRef {
  void toggleProduct(Product product) {
    final next = {...read(productSelectionProvider)};

    if (next.remove(product.id) == null) next[product.id] = product;

    read(productSelectionProvider.notifier).state = next;
  }

  void clearProductSelection() =>
      read(productSelectionProvider.notifier).state = const {};
}

/// The floating selection bar, the phone's version of the web admin's bulk
/// bar: one dark pill whose actions scroll sideways rather than a toolbar
/// that would not fit across 360dp.
///
/// Every action here is one `Product/bulk-update` call, so the bar does the
/// asking, the calling and the reporting, and the list only has to reload.
class ProductBulkBar extends ConsumerStatefulWidget {
  const ProductBulkBar({super.key, required this.onChanged});

  /// Called after a change lands, so the list can refetch.
  final VoidCallback onChanged;

  @override
  ConsumerState<ProductBulkBar> createState() => _ProductBulkBarState();
}

class _ProductBulkBarState extends ConsumerState<ProductBulkBar> {
  bool _busy = false;

  Future<void> _run(BulkProductChange change) async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final ids = ref.read(productSelectionProvider).keys.toList();

    if (ids.isEmpty) return;

    if (ids.length > BulkProductChange.maxProducts) {
      messenger.showSnackBar(
        SnackBar(content: Text(l.bulkTooMany(BulkProductChange.maxProducts))),
      );

      return;
    }

    setState(() => _busy = true);

    try {
      final res = await ref
          .read(productRepositoryProvider)
          .bulkUpdate(ids, change);

      ref.clearProductSelection();
      widget.onChanged();

      final done = l.bulkUpdated(res.updated);

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            res.notFound.isEmpty
                ? done
                : '$done · ${l.bulkSkipped(res.notFound.length)}',
          ),
        ),
      );
    } catch (e) {
      // Nothing was changed — the server applies the batch or refuses it.
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveToCategory() async {
    final l = context.l;
    final categories = ref.read(categoriesProvider).value ?? const <NamedRef>[];

    final chosen = await pickOne<NamedRef>(
      context,
      title: l.bulkMoveTitle,
      items: categories,
      labelOf: (item) => item.name,
      // A product must land somewhere, so there is no "none" to pick.
      allowNone: false,
      idOf: (item) => item.id,
      parentOf: (item) => item.parentId,
    );

    final id = chosen?.value?.id;

    if (id != null) await _run(BulkProductChange.category(id));
  }

  Future<void> _changePrice() async {
    final count = ref.read(productSelectionProvider).length;
    final change = await showBulkPriceSheet(context, count: count);

    if (change != null) await _run(change);
  }

  Future<void> _export() async {
    final selection = ref.read(productSelectionProvider).values.toList();

    if (selection.isEmpty) return;

    await shareProductsCsv(context, selection);
  }

  /// The actions that do not fit on the bar, with room for their full
  /// names. Icon-only buttons would be guesswork, and a horizontal scroller
  /// of labelled ones cut every Georgian word in half.
  Future<void> _more() async {
    final l = context.l;

    await showKomeroSheet<void>(
      context,
      title: l.bulkMoreActions,
      subtitle: l.bulkSelected(ref.read(productSelectionProvider).length),
      builder: (sheet) => Column(
        children: [
          ListTile(
            leading: const Icon(Icons.drive_file_move_outlined),
            title: Text(l.bulkChangeCategory),
            onTap: () {
              Navigator.of(sheet).pop();
              _moveToCategory();
            },
          ),
          ListTile(
            leading: const Icon(Icons.sell_outlined),
            title: Text(l.bulkChangePrice),
            onTap: () {
              Navigator.of(sheet).pop();
              _changePrice();
            },
          ),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: Text(l.exportCsv),
            onTap: () {
              Navigator.of(sheet).pop();
              _export();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final count = ref.watch(productSelectionProvider).length;

    if (count == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Material(
        color: c.overlay,
        borderRadius: BorderRadius.circular(16),
        elevation: 8,
        shadowColor: Colors.black38,
        child: SizedBox(
          height: 56,
          // Fixed slots, nothing scrolling: the count on the left, the two
          // actions that get used most as icons on the right, and the rest
          // behind More. A label as long as "კატეგორიის შეცვლა" cannot fit
          // on this bar in any arrangement, so it does not try.
          child: Row(
            children: [
              _BarIcon(
                icon: Icons.close,
                label: l.clearAll,
                busy: _busy,
                onTap: ref.clearProductSelection,
              ),
              Expanded(
                child: Text(
                  l.bulkSelected(count),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: c.onOverlay,
                  ),
                ),
              ),
              if (_busy)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.onOverlay,
                    ),
                  ),
                )
              else ...[
                _BarIcon(
                  icon: Icons.visibility_outlined,
                  label: l.bulkShow,
                  busy: _busy,
                  onTap: () => _run(BulkProductChange.visibility(true)),
                ),
                _BarIcon(
                  icon: Icons.visibility_off_outlined,
                  label: l.bulkHide,
                  busy: _busy,
                  onTap: () => _run(BulkProductChange.visibility(false)),
                ),
                _BarIcon(
                  icon: Icons.more_horiz,
                  label: l.bulkMoreActions,
                  busy: _busy,
                  onTap: _more,
                ),
              ],
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

/// One round, icon-only control on the bar. The name travels as the tooltip
/// and the accessibility label rather than as text that would not fit.
class _BarIcon extends StatelessWidget {
  const _BarIcon({
    required this.icon,
    required this.label,
    required this.busy,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return IconButton(
      tooltip: label,
      onPressed: busy
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap();
            },
      icon: Icon(icon, size: 21),
      color: c.onOverlay,
      disabledColor: c.onOverlay.withValues(alpha: 0.4),
    );
  }
}

/// Percent, amount or a flat price, the same three the web admin offers.
/// Returns null when the operator backs out.
Future<BulkProductChange?> showBulkPriceSheet(
  BuildContext context, {
  required int count,
}) {
  return showKomeroSheet<BulkProductChange>(
    context,
    title: context.l.bulkChangePrice,
    subtitle: context.l.bulkPriceNote(count),
    builder: (_) => const _PriceBody(),
  );
}

/// What the typed text means for [mode], or null when it cannot be applied.
///
/// A comma is the decimal point on a Georgian or Russian keyboard. Zero is
/// refused for the two relative modes because it changes nothing, −100% or
/// lower would price a catalog at nothing, and a flat price cannot be
/// negative. Same rules as the web admin's price dialog.
num? bulkPriceValue(String raw, BulkPriceMode mode) {
  final parsed = num.tryParse(raw.trim().replaceAll(',', '.'));

  if (parsed == null) return null;

  return switch (mode) {
    BulkPriceMode.set => parsed >= 0 ? parsed : null,
    BulkPriceMode.percent => parsed > -100 && parsed != 0 ? parsed : null,
    BulkPriceMode.amount => parsed != 0 ? parsed : null,
  };
}

class _PriceBody extends StatefulWidget {
  const _PriceBody();

  @override
  State<_PriceBody> createState() => _PriceBodyState();
}

class _PriceBodyState extends State<_PriceBody> {
  final _raw = TextEditingController();
  BulkPriceMode _mode = BulkPriceMode.percent;

  @override
  void dispose() {
    _raw.dispose();
    super.dispose();
  }

  num? get _value => bulkPriceValue(_raw.text, _mode);

  void _submit() {
    final value = _value;

    if (value == null) return;

    Navigator.of(context).pop(BulkProductChange.price(_mode, value));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final value = _value;
    final typed = _raw.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<BulkPriceMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: BulkPriceMode.percent,
              label: Text(l.bulkPricePercent),
            ),
            ButtonSegment(
              value: BulkPriceMode.amount,
              label: Text(l.bulkPriceAmount),
            ),
            ButtonSegment(
              value: BulkPriceMode.set,
              label: Text(l.bulkPriceSet),
            ),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _raw,
          autofocus: true,
          // signed: a price change is as often down as up.
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: switch (_mode) {
              BulkPriceMode.set => l.bulkPriceSetLabel,
              BulkPriceMode.percent => l.bulkPricePercentLabel,
              BulkPriceMode.amount => l.bulkPriceAmountLabel,
            },
            errorText: typed && value == null ? l.bulkPriceInvalid : null,
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: value == null ? null : _submit,
          child: Text(l.apply),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// The selection as a file — the same columns the web admin's export writes,
/// handed to the phone's share sheet rather than downloaded.
Future<void> shareProductsCsv(
  BuildContext context,
  List<Product> products,
) async {
  final l = context.l;

  final rows = <List<String>>[
    [l.name, 'SKU', l.category, l.price, l.discount, l.onHand, l.visibility],
    for (final p in products)
      [
        p.name,
        p.sku ?? '',
        p.category?.name ?? '',
        '${p.price}',
        '${p.discountPrice ?? ''}',
        '${p.stockQuantity ?? 0}',
        p.isActive ? '1' : '0',
      ],
  ];

  // The BOM is what makes Excel read Georgian names as UTF-8 — the same rule
  // sales_export.dart spells out.
  final csv =
      '﻿${rows.map((r) => r.map(escapeCsvField).join(',')).join('\r\n')}';

  final name =
      'komero-products-'
      '${DateTime.now().toIso8601String().substring(0, 10)}.csv';
  final file = File('${(await getTemporaryDirectory()).path}/$name');

  await file.writeAsString(csv, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv')],
      fileNameOverrides: [name],
      subject: l.navProducts,
    ),
  );
}
