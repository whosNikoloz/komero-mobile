import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../models/me.dart';
import '../../models/product.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import '../shell/app_shell.dart' show kNavClearance;
import 'count_detail_screen.dart';
import 'inventory_screen.dart'
    show
        InventorySection,
        inventorySwitcher,
        locationsProvider,
        selectedLocationProvider;
import 'location_chip.dart';
import '../../widgets/select.dart';
import '../auth/access.dart';
import '../../widgets/press.dart';

/// Counts (აღწერა): the sheets, open and applied.
///
/// A count is the one inventory job that takes more than a moment — it is
/// started at a branch, filled in over an hour with a scanner in one hand, and
/// applied when the shelf and the sheet agree. So it lives on the server from
/// the first scan: close the app, hand the phone to the next shift, finish it
/// in the web admin — the sheet is the same row either way.
class CountsScreen extends ConsumerStatefulWidget {
  const CountsScreen({super.key});

  @override
  ConsumerState<CountsScreen> createState() => _CountsScreenState();
}

class _CountsScreenState extends ConsumerState<CountsScreen> {
  StockCountStatus? _status;
  List<StockCountSummary>? _counts;
  Object? _error;
  bool _starting = false;
  StreamSubscription<List<StockCountSummary>>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Cached-then-fresh: the copy on disk paints in the first frame and the
  /// network's replaces it, so reopening the sheets is instant rather than a
  /// spinner's worth of waiting.
  void _load() {
    _sub?.cancel();
    _sub = ref
        .read(inventoryRepositoryProvider)
        .countsLive(
          locationId: ref.read(selectedLocationProvider),
          status: _status,
        )
        .listen(
          (counts) {
            if (!mounted) return;

            setState(() {
              _counts = counts;
              _error = null;
            });
          },
          onError: (Object e) {
            if (mounted) setState(() => _error = e);
          },
        );
  }

  Future<void> _refresh() async {
    _load();

    // Something for the pull gesture to settle against; the stream lands on
    // its own either way.
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  /// Starting a count needs a branch — a sheet of numbers with no shelf behind
  /// it is not a count — so the one branch tenants get it without being asked,
  /// and everybody else picks.
  Future<void> _start() async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final locations = ref.read(locationsProvider).value ?? const [];
    final stockLocations = locations.where((loc) => loc.isActive).toList();

    if (stockLocations.isEmpty) return;

    final options = await showKomeroSheet<_StartOptions>(
      context,
      title: l.newCount,
      builder: (_) => _StartCountSheet(
        locations: stockLocations,
        initialLocationId:
            ref.read(selectedLocationProvider) ?? stockLocations.first.id,
      ),
    );

    if (options == null) return;

    setState(() => _starting = true);

    try {
      final view = await ref
          .read(inventoryRepositoryProvider)
          .startCount(
            locationId: options.locationId,
            categoryId: options.categoryId,
            note: options.note,
          );

      if (!mounted) return;

      await navigator.push(
        MaterialPageRoute(
          builder: (_) =>
              CountDetailScreen(countId: view.count.id, initial: view),
        ),
      );

      if (mounted) _load();
    } on ApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.errorCode == 'count_in_progress' ? l.countInProgress : e.message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _delete(StockCountSummary count) async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);

    final ok = await confirmSheet(
      context,
      title: l.deleteCount,
      message: l.deleteCountWarning,
      confirmLabel: l.delete,
      destructive: true,
    );

    if (!ok) return;

    try {
      await ref.read(inventoryRepositoryProvider).deleteCount(count.id);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }

    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final canManage = ref.allowed(Perm.inventoryCount);

    // The branch filter is shared state, so the list reloads when another
    // screen changes it rather than showing another branch's sheets.
    ref.listen(selectedLocationProvider, (_, _) => _load());

    return AppScaffold(
      title: l.invCounts,
      onTitleTap: (titleContext) =>
          inventorySwitcher(titleContext, InventorySection.counts),
      actions: [
        if (canManage)
          IconButton(
            tooltip: l.newCount,
            onPressed: _starting
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    _start();
                  },
            // Starting a count is a round trip — the wait belongs on the
            // control that started it, in the control's own place.
            icon: _starting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.plus),
          ),
        const SizedBox(width: 4),
      ],
      body: Column(
        children: [
          const SizedBox(height: 8),
          FilterBar(
            labels: [l.all, l.countDraft, l.countApplied],
            selected: _status == null ? 0 : _status!.index + 1,
            onSelect: (i) {
              setState(
                () => _status = i == 0 ? null : StockCountStatus.values[i - 1],
              );
              _load();
            },
          ),
          const SizedBox(height: 8),
          Expanded(child: _body(canManage)),
        ],
      ),
    );
  }

  Widget _body(bool canManage) {
    final l = context.l;

    if (_error case final error? when _counts == null) {
      return ErrorState(error: error, onRetry: _load);
    }

    final counts = _counts;

    if (counts == null) return const SkeletonList(hasThumb: false);

    return PullRefresh(
      onRefresh: _refresh,
      child: counts.isEmpty
          ? ListView(
              children: [
                SizedBox(
                  height: 320,
                  child: EmptyState(
                    message: l.countsEmpty,
                    icon: LucideIcons.clipboard_list,
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: kNavClearance),
              itemCount: counts.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                indent: 20,
                color: context.c.border,
              ),
              itemBuilder: (_, i) => _CountRow(
                count: counts[i],
                onOpen: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CountDetailScreen(countId: counts[i].id),
                    ),
                  );

                  if (mounted) _load();
                },
                onDelete: canManage && counts[i].isDraft
                    ? () => _delete(counts[i])
                    : null,
              ),
            ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.count,
    required this.onOpen,
    required this.onDelete,
  });

  final StockCountSummary count;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          count.locationName ?? l.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusDot(
                        label: count.isDraft ? l.countDraft : l.countApplied,
                        color: count.isDraft ? c.warning : c.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      l.countProgress(count.counted, count.lines),
                      if (count.differences > 0)
                        l.countDifferences(count.differences),
                      if ((count.categoryName ?? '').isNotEmpty)
                        count.categoryName!,
                    ].join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    shortDate(count.appliedAt ?? count.createdAt),
                    style: TextStyle(fontSize: 12, color: c.textDisabled),
                  ),
                ],
              ),
            ),
            if (onDelete != null)
              IconButton(
                tooltip: l.delete,
                onPressed: onDelete,
                icon: Icon(LucideIcons.trash, size: 18, color: c.textMuted),
              )
            else
              Icon(LucideIcons.chevron_right, size: 18, color: c.textDisabled),
          ],
        ),
      ),
    );
  }
}

class _StartOptions {
  _StartOptions({required this.locationId, this.categoryId, this.note});

  final String locationId;
  final String? categoryId;
  final String? note;
}

/// Where, optionally what part of the catalog, and a note for whoever reads
/// the sheet next week.
class _StartCountSheet extends ConsumerStatefulWidget {
  const _StartCountSheet({
    required this.locations,
    required this.initialLocationId,
  });

  final List<StockLocation> locations;
  final String initialLocationId;

  @override
  ConsumerState<_StartCountSheet> createState() => _StartCountSheetState();
}

class _StartCountSheetState extends ConsumerState<_StartCountSheet> {
  final _note = TextEditingController();

  late String _locationId = widget.initialLocationId;
  String? _categoryId;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final categories =
        ref.watch(categoriesProvider).value ?? const <NamedRef>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectField<String>(
          label: l.location,
          value: widget.locations.any((loc) => loc.id == _locationId)
              ? _locationId
              : widget.locations.first.id,
          options: [
            for (final loc in widget.locations)
              SelectOption(
                value: loc.id,
                label: loc.name,
                icon: loc.kind == StockLocationKind.store
                    ? LucideIcons.store
                    : LucideIcons.warehouse,
              ),
          ],
          onChanged: (v) => setState(() => _locationId = v),
        ),
        const SizedBox(height: 12),
        // A phone counts one aisle at a time; a whole-store sheet of 4000
        // lines is the web admin's job. The category is how that is said.
        SelectField<String?>(
          label: l.category,
          value: _categoryId,
          options: [
            SelectOption(value: null, label: l.allCategories),
            for (final category in categories)
              SelectOption(value: category.id, label: category.name),
          ],
          onChanged: (v) => setState(() => _categoryId = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLength: 500,
          maxLines: 2,
          decoration: InputDecoration(labelText: l.note),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _StartOptions(
              locationId: _locationId,
              categoryId: _categoryId,
              note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            ),
          ),
          child: Text(l.startCount),
        ),
      ],
    );
  }
}
