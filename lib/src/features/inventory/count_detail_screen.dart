import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/home_widgets.dart';
import '../../core/net/api_client.dart';
import '../../core/prefs.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/excel.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import 'add_unlisted.dart';
import 'count_scan_screen.dart';
import 'excel_button.dart';
import 'location_chip.dart' show FilterBar;
import 'inventory_screen.dart' show locationsProvider, reloadStock;
import 'product_search_field.dart';
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/product_thumb.dart';
import '../shell/app_route.dart';

enum _LineFilter { all, uncounted, differences }

/// One count sheet: what the system expects, what the shelf actually holds,
/// and the moment the second replaces the first.
///
/// Counted numbers are absolute, never deltas — "this shelf holds 14" means
/// the same whenever it reaches the server, which is what lets a save wait in
/// the offline queue while the operator walks out of the cellar.
class CountDetailScreen extends ConsumerStatefulWidget {
  const CountDetailScreen({super.key, required this.countId, this.initial});

  final String countId;

  /// Handed over by the screen that started the count, so it opens on the
  /// lines instead of fetching what it was just given.
  final StockCountView? initial;

  @override
  ConsumerState<CountDetailScreen> createState() => _CountDetailScreenState();
}

class _CountDetailScreenState extends ConsumerState<CountDetailScreen> {
  /// Edits not yet sent, product id → counted. Absolute numbers, so the last
  /// value for a product wins and a replay cannot double anything.
  final _pending = <String, int>{};

  /// What the other branches hold, product id → rows. The sheet itself only
  /// knows its own branch, so each line asks once, when it first scrolls in.
  // ponytail: one request per visible line; a bulk read if sheets get long.
  final _branches = <String, Future<List<ProductLocationStock>>>{};

  Future<List<ProductLocationStock>> _branchesOf(String productId) =>
      _branches.putIfAbsent(
        productId,
        () => ref.read(locationRepositoryProvider).forProduct(productId),
      );

  StockCountView? _view;
  Object? _error;
  _LineFilter _filter = _LineFilter.all;
  String _query = '';
  bool _saving = false;
  bool _applying = false;

  /// What [_query] finds in the store but not on this sheet.
  List<UnlistedProduct> _outside = const [];
  Timer? _debounce;

  /// Goes up to empty the search box, which keeps its own text.
  int _searches = 0;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    _view = widget.initial;
    if (_view == null) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String value) {
    final term = value.trim();

    _debounce?.cancel();
    setState(() {
      _query = term;
      _outside = const [];
    });

    if (term.length < 2 || !(_view?.count.isDraft ?? false)) return;

    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final found = await ref
            .read(inventoryRepositoryProvider)
            .searchOutsideCount(widget.countId, term);

        // Not the answer to an older text.
        if (mounted && term == _query) setState(() => _outside = found);
      } on ApiException {
        // No signal, or applied meanwhile: the sheet itself is still searched.
      }
    });
  }

  /// Asks, puts [product] on the sheet as not counted, then asks its number.
  Future<void> _join(UnlistedProduct product) async {
    if (_joining) return;

    _joining = true;
    FocusScope.of(context).unfocus();

    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);

    try {
      if (!await askToAdd(
        context,
        product,
        question: l.countAddQuestion,
        confirmLabel: l.countAdd,
      )) {
        return;
      }

      await ref.read(inventoryRepositoryProvider).saveCountLines(
        widget.countId,
        [StockCountLineInput(productId: product.productId, join: true)],
        label: product.label,
      );
      await _load();

      if (!mounted) return;

      setState(() => _searches++);
      _search('');

      final joined = _view!.lines.any((x) => x.productId == product.productId);
      final counted = joined
          ? await _askCounted(context, name: product.label)
          : null;

      if (counted != null && mounted) {
        setState(() => _pending[product.productId] = counted);
      }
    } on WriteQueued {
      messenger.showSnackBar(SnackBar(content: Text(l.savedOffline)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      _joining = false;
    }
  }

  Future<void> _load() async {
    try {
      final view = await ref
          .read(inventoryRepositoryProvider)
          .count(widget.countId);

      if (!mounted) return;

      setState(() {
        _view = view;
        _error = null;
      });

      final id = LiveActivity.countId(widget.countId);

      if (view.count.isDraft) {
        LiveActivity.update(id, _progress(view.count));
      } else {
        LiveActivity.end(id, _progress(view.count));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  int? _countedOf(StockCountLine line) =>
      _pending[line.productId] ?? line.counted;

  Future<void> _save() async {
    if (_pending.isEmpty) return;

    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final lines = [
      for (final entry in _pending.entries)
        StockCountLineInput(productId: entry.key, counted: entry.value),
    ];

    setState(() => _saving = true);

    try {
      await ref
          .read(inventoryRepositoryProvider)
          .saveCountLines(
            widget.countId,
            lines,
            label: _view?.count.locationName ?? l.invCounts,
          );

      _pending.clear();
      messenger.showSnackBar(SnackBar(content: Text(l.countSaved)));
      await _load();
    } on WriteQueued {
      // Parked, not lost: the sheet keeps the numbers on screen and they go
      // out with the queue. Clearing them here would be a lie in the other
      // direction — the server does not have them yet.
      messenger.showSnackBar(SnackBar(content: Text(l.savedOffline)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  LiveState _progress(StockCountSummary count) => LiveState(
    headline: context.l.countProgress(count.counted, count.lines),
    detail: count.categoryName ?? '',
    done: count.counted,
    total: count.lines,
  );

  Future<void> _scan() async {
    final count = _view?.count;

    // Picking up the scanner is the start of the work: from here the count
    // stays on the Lock Screen until it is applied or swiped away.
    if (count != null) {
      LiveActivity.start(
        LiveActivity.countId(widget.countId),
        kind: 'count',
        title: count.locationName ?? context.l.invCounts,
        url: AppRoute(
          AppScreen.count,
          id: widget.countId,
          store: ref.read(sessionProvider).domain,
        ).url,
        state: _progress(count),
      );
    }

    final scanned = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CountScanScreen(
          countId: widget.countId,
          locationName: _view?.count.locationName,
          progress: count,
        ),
      ),
    );

    if (scanned == true && mounted) await _load();
  }

  /// The one irreversible step. Everything it is about to do is on the sheet
  /// before the button: how many lines, how many differ, what happens to the
  /// products nobody counted.
  Future<void> _apply() async {
    final view = _view;

    if (view == null) return;

    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);

    if (_pending.isNotEmpty) await _save();

    if (!mounted) return;

    final moved = view.lines.where((line) => line.moved).length;
    final uncounted = view.lines.where((line) => !line.isCounted).length;

    final zeroUncounted = await showKomeroSheet<bool>(
      context,
      title: l.applyCount,
      subtitle: l.applyCountHint,
      builder: (sheetContext) => _ApplyOptions(
        uncounted: uncounted,
        moved: moved,
        onPick: (zero) => Navigator.pop(sheetContext, zero),
      ),
    );

    if (zeroUncounted == null || !mounted) return;

    setState(() => _applying = true);

    try {
      var result = await _applyOnce(zeroUncounted, confirmMoved: false);

      if (result == null && mounted) {
        // 409: a counted shelf moved between the count and the apply. The
        // operator decides, with the number in front of them.
        final ok = await confirmSheet(
          context,
          title: l.applyCount,
          message: l.countMoved(moved),
          confirmLabel: l.applyAnyway,
        );

        if (!ok) return;

        result = await _applyOnce(zeroUncounted, confirmMoved: true);
      }

      if (result == null || !mounted) return;

      // The numbers on every other screen are now the ones this sheet wrote.
      reloadStock(ref);
      ref.invalidate(locationsProvider);

      messenger.showSnackBar(
        SnackBar(
          content: Text(l.countAppliedResult(result.applied, result.unchanged)),
        ),
      );

      await _load();
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  /// null when the server refused because a shelf moved; anything else throws.
  Future<StockCountApplyResult?> _applyOnce(
    bool zeroUncounted, {
    required bool confirmMoved,
  }) async {
    final messenger = ScaffoldMessenger.of(context);

    try {
      return await ref
          .read(inventoryRepositoryProvider)
          .applyCount(
            widget.countId,
            zeroUncounted: zeroUncounted,
            confirmMoved: confirmMoved,
          );
    } on ApiException catch (e) {
      if (e.errorCode == 'stock_changed' && !confirmMoved) return null;

      messenger.showSnackBar(SnackBar(content: Text(e.message)));

      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final view = _view;

    if (_error case final error? when view == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.invCounts)),
        body: ErrorState(error: error, onRetry: _load),
      );
    }

    if (view == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.invCounts)),
        body: const SkeletonList(hasThumb: true),
      );
    }

    final editable = view.count.isDraft;
    final query = _query.toLowerCase();
    final lines = view.lines.where((line) {
      final counted = _countedOf(line);

      final matchesFilter = switch (_filter) {
        _LineFilter.all => true,
        _LineFilter.uncounted => counted == null,
        _LineFilter.differences => counted != null && counted != line.current,
      };

      if (!matchesFilter) return false;
      if (query.isEmpty) return true;

      return line.name.toLowerCase().contains(query) ||
          (line.sku?.toLowerCase().contains(query) ?? false) ||
          (line.barcode?.toLowerCase().contains(query) ?? false);
    }).toList();

    return Scaffold(
      backgroundColor: c.card,
      appBar: AppBar(
        title: Text(view.count.locationName ?? l.invCounts),
        actions: [
          if (editable)
            IconButton(
              tooltip: l.scanToCount,
              onPressed: _scan,
              icon: const Icon(LucideIcons.scan_barcode),
            ),
          if (ref.allowed(Perm.inventoryExport))
          InventoryExcelButton(
            entity: InventoryExcel.counts,
            request: () => {'documentId': widget.countId},
          ),
        ],
      ),
      body: Column(
        children: [
          _CountHeader(count: view.count, pending: _pending.length),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: ProductSearchField(
              key: ValueKey(_searches),
              onChanged: _search,
            ),
          ),
          const SizedBox(height: 10),
          FilterBar(
            labels: [l.all, l.notCounted, l.transferDifferences],
            selected: _filter.index,
            onSelect: (i) => setState(() => _filter = _LineFilter.values[i]),
            // The sheet belongs to one branch already.
            trailing: const SizedBox.shrink(),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: lines.isEmpty && _outside.isEmpty
                ? EmptyState(
                    message: view.lines.isEmpty
                        ? l.countEmptyLines
                        : l.noResults,
                    icon: LucideIcons.clipboard_list,
                  )
                : ListView.separated(
                    // The header, then what is not on the sheet.
                    itemCount:
                        lines.length +
                        (_outside.isEmpty ? 0 : _outside.length + 1),
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, thickness: 1, color: c.border),
                    itemBuilder: (_, i) {
                      if (i == lines.length) return const _OutsideHeader();

                      if (i > lines.length) {
                        final product = _outside[i - lines.length - 1];

                        return _OutsideRow(
                          product: product,
                          onTap: _applying ? null : () => _join(product),
                        );
                      }

                      return _CountLineRow(
                        key: ValueKey(lines[i].productId),
                        line: lines[i],
                        branches: _branchesOf(lines[i].productId),
                        locationId: view.count.locationId,
                        counted: _countedOf(lines[i]),
                        dirty: _pending.containsKey(lines[i].productId),
                        enabled: editable && !_applying,
                        onChanged: (value) => setState(() {
                          _pending[lines[i].productId] = value;
                        }),
                      );
                    },
                  ),
          ),
          if (editable)
            _CountActions(
              pending: _pending.length,
              saving: _saving,
              applying: _applying,
              onSave: _pending.isEmpty || _saving ? null : _save,
              onApply: _applying ? null : _apply,
            ),
        ],
      ),
    );
  }
}

/// A typed count, or null when it was closed or is not one.
Future<int?> _askCounted(BuildContext context, {String? name}) async {
  final l = context.l;
  final typed = await promptSheet(
    context,
    title: l.counted,
    message: name,
    label: l.newQuantity,
    confirmLabel: l.save,
    maxLines: 1,
  );
  final parsed = int.tryParse(typed?.trim() ?? '');

  return parsed != null && parsed >= 0 ? parsed : null;
}

class _OutsideHeader extends StatelessWidget {
  const _OutsideHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      color: c.surfaceHover,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Text(
        context.l.countOutside,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: c.textSecondary,
        ),
      ),
    );
  }
}

/// A product the search found outside the sheet; a tap offers to add it.
class _OutsideRow extends StatelessWidget {
  const _OutsideRow({required this.product, required this.onTap});

  final UnlistedProduct product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            ProductThumb(
              productId: product.productId,
              path: product.image,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      context.l.stockHere(product.quantity),
                      if (product.details.isNotEmpty) product.details,
                    ].join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.circle_plus, size: 22, color: c.primary),
          ],
        ),
      ),
    );
  }
}

/// The three numbers that say whether the sheet is finished.
class _CountHeader extends StatelessWidget {
  const _CountHeader({required this.count, required this.pending});

  final StockCountSummary count;
  final int pending;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusDot(
                label: count.isDraft ? l.countDraft : l.countApplied,
                color: count.isDraft ? c.warning : c.success,
              ),
              const Spacer(),
              Text(
                shortDate(count.appliedAt ?? count.createdAt),
                style: TextStyle(fontSize: 11.5, color: c.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            [
              l.countProgress(count.counted, count.lines),
              if (count.differences > 0) l.countDifferences(count.differences),
              if (pending > 0) '${l.save}: $pending',
            ].join('  ·  '),
            style: TextStyle(fontSize: 12.5, color: c.textSecondary),
          ),
          if (count.note case final note? when note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              note,
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: c.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CountLineRow extends StatelessWidget {
  const _CountLineRow({
    super.key,
    required this.line,
    required this.branches,
    required this.locationId,
    required this.counted,
    required this.dirty,
    required this.enabled,
    required this.onChanged,
  });

  final StockCountLine line;
  final Future<List<ProductLocationStock>> branches;

  /// The branch being counted, whose number is already on the line.
  final String? locationId;
  final int? counted;
  final bool dirty;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    // Against the live quantity, not the one captured when the line was made:
    // the difference the operator is about to write is the one against what
    // the shelf holds now.
    final difference = counted == null ? null : counted! - line.current;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          ProductThumb(
            productId: line.productId,
            path: line.image,
            size: 40,
            zoomable: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      // The number the shelf is checked against, so it is the
                      // loudest thing in the row after the count itself.
                      child: Text.rich(
                        TextSpan(
                          text: '${l.expectedQty} ',
                          children: [
                            TextSpan(
                              text: '${line.current}',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: c.text,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.2,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    if (difference != null && difference != 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        difference > 0 ? '+$difference' : '$difference',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: difference > 0 ? c.success : c.warning,
                        ),
                      ),
                    ],
                    if (line.moved) ...[
                      const SizedBox(width: 8),
                      Icon(LucideIcons.triangle_exclamation_point, size: 13, color: c.error),
                    ],
                    if (dirty) ...[
                      const SizedBox(width: 6),
                      Icon(LucideIcons.pencil, size: 12, color: c.info),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                _OtherBranches(branches: branches, locationId: locationId),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _CountedStepper(
            value: counted,
            enabled: enabled,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// What every other branch has: "27 Orkhevi · 0 Pekini". A zero is said, not
/// left out: a missing branch reads as an error. The most units come first, and
/// the number leads, so a long name is what gets cut and never the quantity.
class _OtherBranches extends ConsumerWidget {
  const _OtherBranches({required this.branches, required this.locationId});

  final Future<List<ProductLocationStock>> branches;
  final String? locationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final lowStock = ref.watch(prefsProvider.select((p) => p.lowStock));

    // The balances list's colours: red for none, amber up to the low line.
    Color? alarm(int units) => units <= 0
        ? c.error
        : units <= lowStock
        ? c.warning
        : null;

    // Small on purpose: background to the expected number above it.
    final muted = TextStyle(fontSize: 10.5, height: 1.2, color: c.textMuted);

    // Fixed height: a row that grew when its answer landed would move the
    // stepper from under the operator's thumb.
    return SizedBox(
      height: 16,
      child: FutureBuilder(
        future: branches,
        builder: (context, snapshot) {
          final rows = snapshot.data;

          if (rows == null) return const SizedBox.shrink();

          final others =
              rows.where((r) => r.locationId != locationId).toList()
                ..sort((a, b) => b.quantity.compareTo(a.quantity));

          if (others.isEmpty) {
            return Text(
              context.l.notInOtherBranches,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: muted,
            );
          }

          return Text.rich(
            TextSpan(
              children: [
                for (final (i, r) in others.indexed) ...[
                  if (i > 0) const TextSpan(text: '  ·  '),
                  TextSpan(
                    text: '${r.quantity} ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: alarm(r.quantity) ?? c.textSecondary,
                    ),
                  ),
                  // The address after the comma would push the next one out.
                  TextSpan(
                    text: r.locationName.split(',').first,
                    style: TextStyle(color: alarm(r.quantity)),
                  ),
                ],
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          );
        },
      ),
    );
  }
}

/// Minus, the number, plus — and the number itself opens a keypad, because
/// a shelf of 240 is not reached eight taps at a time.
class _CountedStepper extends StatelessWidget {
  const _CountedStepper({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final int? value;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      decoration: BoxDecoration(
        color: c.surfaceHover,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: LucideIcons.minus,
            // Zero is a real count — the shelf is empty — so it stops there
            // rather than going negative.
            onTap: enabled && (value ?? 0) > 0
                ? () => onChanged((value ?? 0) - 1)
                : null,
          ),
          InkWell(
            onTap: enabled
                ? () async {
                    final typed = await _askCounted(context);

                    if (typed != null) onChanged(typed);
                  }
                : null,
            child: SizedBox(
              width: 40,
              height: 44,
              child: Center(
                child: Text(
                  value?.toString() ?? '—',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: value == null ? c.textDisabled : c.text,
                  ),
                ),
              ),
            ),
          ),
          _StepButton(
            icon: LucideIcons.plus,
            onTap: enabled ? () => onChanged((value ?? 0) + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 40,
        height: 44,
        child: Icon(
          icon,
          size: 20,
          color: onTap == null ? c.textDisabled : c.textSecondary,
        ),
      ),
    );
  }
}

/// What happens to the products nobody counted, which is the whole difference
/// between counting one aisle and counting the shop.
class _ApplyOptions extends StatelessWidget {
  const _ApplyOptions({
    required this.uncounted,
    required this.moved,
    required this.onPick,
  });

  final int uncounted;
  final int moved;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (moved > 0) ...[
          Row(
            children: [
              Icon(LucideIcons.triangle_exclamation_point, size: 16, color: c.error),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l.countMoved(moved),
                  style: TextStyle(fontSize: 12.5, color: c.error),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        FilledButton(
          onPressed: () => onPick(false),
          child: Text(l.uncountedKeep),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: uncounted == 0 ? null : () => onPick(true),
          child: Text(l.uncountedZero),
        ),
      ],
    );
  }
}

/// Save what is in hand, or write the whole sheet into stock.
class _CountActions extends StatelessWidget {
  const _CountActions({
    required this.pending,
    required this.saving,
    required this.applying,
    required this.onSave,
    required this.onApply,
  });

  final int pending;
  final bool saving;
  final bool applying;
  final VoidCallback? onSave;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onSave,
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : SegmentLabel(
                          pending == 0 ? l.save : '${l.save} ($pending)',
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onApply,
                  child: applying
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.primaryForeground,
                          ),
                        )
                      : SegmentLabel(l.applyCount),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
