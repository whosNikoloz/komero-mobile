import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/net/offline_queue.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/excel.dart';
import '../../models/inventory.dart';
import '../../models/perm.dart';
import '../../widgets/common.dart';
import '../../widgets/select.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import '../auth/access.dart';
import 'excel_button.dart' show shareExcel;
import 'inventory_screen.dart' show locationsProvider, reloadStock;
import 'paged_list.dart';
import 'product_search_field.dart';
import 'quantity_saver.dart';
import 'stock_filter_sheet.dart';
import 'transfer_scan_screen.dart';
import '../../widgets/press.dart';
import 'transfers_screen.dart' show TransferStatusDot;
import '../../widgets/product_thumb.dart';

/// One transfer: the receiver orders, the sender collects, the receiver counts
/// what arrived.
///
/// What is typed saves by itself; the button at the bottom finishes the step.
/// Whoever's branch is not at work sees the same screen without fields.
///
/// Until the other side finishes, the step before can be corrected: the same
/// screen again as that step had it, saved all at once by a button.
class TransferDetailScreen extends ConsumerStatefulWidget {
  const TransferDetailScreen({super.key, required this.transferId});

  final String transferId;

  @override
  ConsumerState<TransferDetailScreen> createState() =>
      _TransferDetailScreenState();
}

class _TransferDetailScreenState extends ConsumerState<TransferDetailScreen> {
  late final InventoryRepository _repo = ref.read(inventoryRepositoryProvider);
  late final QuantitySaver _saver;
  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<DroppedWrite> _dropped;

  TransferOrderView? _view;
  Object? _error;

  /// Goes up with every load, so a slow answer never replaces a newer one.
  int _asked = 0;

  /// Typed since the last load began: that answer may be older than the save.
  final _typed = <String>{};

  /// Something the screen shows is not what the server has, or the step is
  /// over: whatever was about to happen must not.
  bool _interrupted = false;

  /// The server said this step is not ours, whatever the phone thinks.
  bool _denied = false;
  bool _leaving = false;
  bool _toldOffline = false;
  bool _finishing = false;
  bool _exporting = false;

  /// The lines touched while correcting the step before, by product; null when
  /// it is not being corrected. Nothing here is saved before the button.
  Map<String, TransferOrderLine>? _edits;

  /// What is on screen: the transfer, or the step of it being corrected.
  TransferOrderView? get _shown => switch (_edits) {
    final edits? => _view?.correcting(edits),
    null => _view,
  };

  /// What a correction would send; an emptied field is 0.
  Map<String, int> get _changes {
    final edits = _edits;
    final before = _view?.correcting(const {});

    if (edits == null || before == null) return const {};

    final step = before.transfer.status;
    final saved = {
      for (final line in before.lines) line.productId: line.entered(step) ?? 0,
    };

    return {
      for (final edit in edits.values)
        if ((edit.entered(step) ?? 0) != (saved[edit.productId] ?? 0))
          edit.productId: edit.entered(step) ?? 0,
    };
  }

  String _query = '';
  Timer? _debounce;

  /// Quantities are the sender's.
  StockListFilter _filter = const StockListFilter();
  String? _receiverStatus;

  /// The products of the picked view (in the order, left, different) when it
  /// was opened, null for all of them. A snapshot, so a row does not leave
  /// while its number is retyped.
  Set<String>? _only;
  _LineView _lineView = _LineView.all;

  @override
  void initState() {
    super.initState();
    _saver = QuantitySaver(
      _send,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
    _lifecycle = AppLifecycleListener(onHide: () => _saver.flush());
    // The shell says what was refused; here the numbers have to follow.
    _dropped = OfflineQueue.dropped.listen((dropped) {
      if (!dropped.write.path.contains(widget.transferId)) return;

      _interrupted = true;
      _load();
    });
    KomeroApi.offline.addListener(_onSignal);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _lifecycle.dispose();
    _dropped.cancel();
    KomeroApi.offline.removeListener(_onSignal);
    _saver.flush();
    super.dispose();
  }

  /// Back online: the copy on screen gives way to the real thing.
  void _onSignal() {
    if (mounted && !KomeroApi.offline.value) _load();
  }

  void _say(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _reason(ApiException e) => e.status == 0
      ? context.l.transferNeedsConnection
      : context.l.transferError(e.errorCode) ?? e.message;

  Future<void> _load() async {
    final asked = ++_asked;

    _typed.clear();

    try {
      // Numbers parked without a signal belong in what is about to be read.
      await _repo.drainTransfer(widget.transferId);

      final view = await _repo.transfer(widget.transferId);

      if (mounted && asked == _asked) _accept(view);
    } on ApiException catch (e) {
      if (!mounted || asked != _asked) return;
      // Only this one: the others load again, and this is the load.
      if (e.errorCode == 'transfer_not_found' && _stepOver(e)) return;

      if (_view != null) {
        _say(_reason(e));
      } else {
        setState(() => _error = e);
      }
    }
  }

  /// Shows [view], keeping the numbers of this step it cannot know about yet.
  void _accept(TransferOrderView view) {
    final old = _view;

    // What was being corrected is not what is there any more.
    if (_edits != null &&
        (old?.transfer.status != view.transfer.status ||
            old?.transfer.seen != view.transfer.seen)) {
      _closeEdit();
      _say(context.l.transferErrorChanged);
    }

    setState(() {
      _error = null;

      if (old == null || old.transfer.status != view.transfer.status) {
        // A new step starts clean.
        _saver.clear();
        _typed.clear();
        _denied = false;
        _query = '';
        _only = null;
        _lineView = _LineView.all;
        _view = view;

        return;
      }

      final step = view.transfer.status;
      final kept = {
        for (final line in old.lines)
          if (_saver.isWaiting(line.productId) ||
              _typed.contains(line.productId) ||
              line.isTooMany(step))
            line.productId: line,
      };

      _view = view.withLines([
        for (final line in view.lines)
          line.withEntered(
            step,
            (kept.remove(line.productId) ?? line).entered(step),
          ),
        // Only an order takes products by typing. Later, one that is gone was
        // taken out of it.
        if (step == TransferStatus.draft) ...kept.values,
      ]);
    });
  }

  /// Handles the refusals that mean this screen is out of date.
  bool _stepOver(ApiException e) {
    switch (e.errorCode) {
      case 'transfer_step_finished' ||
          'transfer_changed' ||
          'transfer_wrong_step' ||
          'transfer_not_draft':
        _load();
      case 'branch_denied':
        setState(() => _denied = true);
        _load();
      case 'transfer_not_found':
        _saver.clear();

        if (!_leaving) {
          _leaving = true;
          _say(_reason(e));
          Navigator.of(context).pop();
        }

        return true;
      default:
        return false;
    }

    _interrupted = true;
    _saver.clear();
    _typed.clear();
    if (_edits != null) _closeEdit();
    _say(_reason(e));

    return true;
  }

  Future<void> _send(Map<String, int?> lines) async {
    final transfer = _view!.transfer;

    try {
      await _repo.saveTransferLines(
        transfer.id,
        transfer.status,
        lines,
        label: '${transfer.fromLocationName} → ${transfer.toLocationName}',
      );
      _toldOffline = false;
    } on WriteQueued {
      if (mounted && !_toldOffline) {
        _toldOffline = true;
        _say(context.l.savedOffline);
      }

      rethrow;
    } on ApiException catch (e) {
      if (e.errorCode == 'product_not_in_transfer') {
        return _sendWhatIsLeft(lines, e);
      }
      if (!mounted) rethrow;
      if (_stepOver(e)) return;

      _say(_reason(e));
      rethrow;
    }
  }

  /// The receiver took a product out of the order while its number was typed:
  /// that number is dropped, the others are saved.
  Future<void> _sendWhatIsLeft(
    Map<String, int?> lines,
    ApiException refusal,
  ) async {
    final shown = _view!.transfer;
    final fresh = await _repo.transfer(shown.id);
    final still = {for (final line in fresh.lines) line.productId};
    final left = {
      for (final line in lines.entries)
        if (still.contains(line.key)) line.key: line.value,
    };

    // Nothing is gone after all: sending the same again would not end.
    if (left.length == lines.length) throw refusal;

    for (final id in lines.keys) {
      if (left.containsKey(id)) continue;

      _typed.remove(id);
      _saver.drop(id);
    }

    // Whatever was about to happen was decided on the old numbers.
    _interrupted = true;

    if (mounted) {
      _asked++;
      _accept(fresh);
      _say(context.l.transferErrorChanged);
    }

    if (left.isNotEmpty && fresh.transfer.status == shown.status) {
      await _send(left);
    }
  }

  Future<void> _startEdit() async {
    // Someone with both branches may have typed into this step as well.
    if (!await _saver.flush() || !mounted) return;

    setState(() {
      _resetView();
      // An order opens on every product, to add more; what is in it already is
      // one tap away.
      _edits = {};
    });
  }

  void _closeEdit() => setState(() {
    _resetView();
    _edits = null;
  });

  void _resetView() {
    _debounce?.cancel();
    _query = '';
    _only = null;
    _lineView = _LineView.all;
  }

  Future<void> _cancelEdit() async {
    if (_finishing) return;

    final l = context.l;

    if (_changes.isNotEmpty &&
        !await confirmSheet(
          context,
          title: l.transferLeaveTitle,
          message: l.transferLeaveBody,
          confirmLabel: l.transferLeave,
          destructive: true,
        )) {
      return;
    }

    if (mounted && !_finishing && _edits != null) _closeEdit();
  }

  Future<void> _saveEdit() async {
    final l = context.l;
    final shown = _view!.transfer;
    final changes = _changes;

    if (_finishing || changes.isEmpty) return;

    setState(() => _finishing = true);

    try {
      final view = await _repo.editTransferStage(shown, changes);

      if (!mounted) return;

      // Outranks a load that was asked before the correction.
      _asked++;
      _typed.clear();
      _closeEdit();
      _accept(view);
      _say(l.transferChangesSaved);

      // The sender's stock followed the difference.
      if (shown.status == TransferStatus.collected) {
        reloadStock(ref);
        ref.invalidate(locationsProvider);
      }
    } on ApiException catch (e) {
      if (!mounted || _stepOver(e)) return;

      _say(e.status == 0 ? l.transferEditNeedsConnection : _reason(e));

      // What was typed stays, over the sender's stock as it is now.
      if (e.errorCode == 'insufficient_stock') await _load();
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  static Set<String> _orderedIn(TransferOrderView view) => {
    for (final line in view.lines)
      if (line.ordered > 0) line.productId,
  };

  void _setQuantity(TransferOrderLine line, int? quantity) {
    if (_edits case final edits?) {
      final step = _shown!.transfer.status;

      return setState(
        () => edits[line.productId] = line.withEntered(step, quantity),
      );
    }

    final view = _view!;
    final step = view.transfer.status;
    final next = line.withEntered(step, quantity);
    final known = view.lines.any((l) => l.productId == line.productId);

    setState(() {
      _typed.add(line.productId);
      _view = view.withLines([
        for (final l in view.lines) l.productId == line.productId ? next : l,
        if (!known) next,
      ]);
    });

    // The server refuses it, and would refuse the rest of the save with it.
    if (next.isTooMany(step)) {
      _saver.drop(line.productId);
    } else {
      _saver.set(line.productId, quantity);
    }
  }

  bool get _refused {
    final view = _view;

    return view != null &&
        view.lines.any((l) => l.isTooMany(view.transfer.status));
  }

  /// Everything typed is on the server, not merely parked.
  Future<bool> _settle() async {
    final l = context.l;

    _interrupted = false;

    if (!await _saver.flush()) return false;

    if (!await _repo.drainTransfer(widget.transferId)) {
      _say(l.transferNeedsConnection);

      return false;
    }

    return mounted && !_interrupted;
  }

  Future<void> _finish() async {
    final l = context.l;
    final step = _view!.transfer.status;

    if (_finishing || _edits != null) return;

    setState(() => _finishing = true);

    try {
      if (!await _settle() || !mounted) return;

      final empty = step == TransferStatus.draft
          ? 0
          : _view!.lines.where((line) => line.entered(step) == null).length;

      if (empty > 0 &&
          !await confirmSheet(
            context,
            title: _finishLabel(l, step),
            message: l.transferEmptyBecomeZero(empty),
            confirmLabel: _finishLabel(l, step),
          )) {
        return;
      }

      if (!mounted || _view!.transfer.status != step) return;

      final view = await _repo.finishTransferStep(_view!.transfer);

      if (!mounted) return;

      // Outranks a load that was asked before the step was finished.
      _asked++;
      _accept(view);

      if (step != TransferStatus.draft) {
        reloadStock(ref);
        ref.invalidate(locationsProvider);
      }

      // The next step is other people's work, on another day: this one ends
      // here, and theirs is opened from the list. A received transfer stays,
      // to show what did not add up.
      final navigator = Navigator.of(context);

      if (view.transfer.status.isOpen && navigator.canPop()) {
        _say(l.transferStatusLabel(view.transfer.status));
        navigator.pop();
      }
    } on ApiException catch (e) {
      if (!mounted || _stepOver(e)) return;

      _say(_reason(e));
      // The sender's stock may have changed: the fresh numbers show which rows
      // are short.
      await _load();
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _scan() async {
    final l = context.l;
    final step = _view!.transfer.status;

    // A typed quantity goes first: the scan adds to it.
    if (_refused) return _say(l.transferFixRed);
    if (!await _saver.flush() || !mounted) return;
    if (_view!.transfer.status != step) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TransferScanScreen(
          transferId: widget.transferId,
          step: step,
          names: {for (final line in _view!.lines) line.productId: line.name},
        ),
      ),
    );

    if (mounted) await _load();
    _pickAgain();
  }

  void _pick(_LineView view) => setState(() {
    final shown = _shown!;
    final step = shown.transfer.status;

    _lineView = view;
    _only = view == _LineView.all
        ? null
        : {
            for (final line in shown.lines)
              if (view.holds(line, step)) line.productId,
          };
  });

  /// After a scan or a refresh, what is done by now leaves the view.
  void _pickAgain() {
    if (mounted && _lineView != _LineView.all) _pick(_lineView);
  }

  Future<void> _export() async {
    final lang = Localizations.localeOf(context).languageCode == 'en'
        ? 'en'
        : 'ka';

    setState(() => _exporting = true);

    try {
      await _saver.flush();

      final file = await _repo.transferExcel(widget.transferId, lang);

      if (file is ExcelFile) await shareExcel(file);
    } on ApiException catch (e) {
      if (mounted) _say(_reason(e));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _delete() async {
    final l = context.l;
    final sure = await confirmSheet(
      context,
      title: l.delete,
      message: l.transferDeleteBody,
      confirmLabel: l.delete,
      destructive: true,
    );

    if (!sure || !mounted) return;

    try {
      await _repo.deleteTransfer(widget.transferId);

      if (!mounted || _leaving) return;

      _leaving = true;
      _saver.clear();
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted && !_stepOver(e)) _say(_reason(e));
    }
  }

  /// Back while something is not saved yet.
  Future<void> _leave() async {
    if (_edits != null) return _cancelEdit();

    final l = context.l;
    final saved = await _saver.flush();

    if (!mounted || _leaving) return;

    if ((!saved || _refused) &&
        !await confirmSheet(
          context,
          title: l.transferLeaveTitle,
          message: l.transferLeaveBody,
          confirmLabel: l.transferLeave,
          destructive: true,
        )) {
      return;
    }

    if (!mounted || _leaving) return;

    _leaving = true;
    Navigator.of(context).pop();
  }

  Future<void> _openFilters() async {
    final next = await showStockFilterSheet(
      context,
      current: _filter,
      quantityLabel: context.l.transferSenderStock,
    );

    if (next != null && mounted) setState(() => _filter = next);
  }

  void _search(String term, {required bool ordering}) {
    _debounce?.cancel();

    void apply() {
      if (mounted) setState(() => _query = term.trim());
    }

    // The catalog is searched by the server, the lines right here.
    ordering
        ? _debounce = Timer(const Duration(milliseconds: 350), apply)
        : apply();
  }

  static String _quantityLabel(L l, TransferStatus step) => switch (step) {
    TransferStatus.draft => l.transferOrdered,
    TransferStatus.submitted => l.transferCollectedQty,
    _ => l.transferArrived,
  };

  static String _finishLabel(L l, TransferStatus step) => switch (step) {
    TransferStatus.draft => l.transferSubmit,
    TransferStatus.submitted => l.transferCollect,
    _ => l.transferReceive,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final view = _shown;

    if (view == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.invTransfers)),
        body: switch (_error) {
          final error? => ErrorState(error: error, onRetry: _load),
          _ => const SkeletonList(hasThumb: true),
        },
      );
    }

    final transfer = view.transfer;
    final step = transfer.status;
    final own = ref.watch(locationsProvider).value ?? const [];
    final editing = _edits != null;

    bool worksOn(TransferOrder? t) =>
        t != null &&
        t.status.isOpen &&
        !_denied &&
        ref.allowed(Perm.inventoryTransfer) &&
        own.any((branch) => branch.id == t.stepLocationId);

    final mine = worksOn(transfer);
    // Whoever finished the step before may correct it.
    final canEdit = !editing && worksOn(transfer.corrected);
    final ordering = mine && step == TransferStatus.draft;
    final places = view.places;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    Widget row(TransferOrderLine line) => _LineRow(
      key: ValueKey(line.productId),
      line: line,
      transfer: transfer,
      places: places,
      quantityLabel: _quantityLabel(l, step),
      editable: mine && !_finishing,
      onChanged: (quantity) => _setQuantity(line, quantity),
    );

    return PopScope(
      canPop: !editing && _saver.isEmpty && !_refused,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        backgroundColor: c.card,
        appBar: AppBar(
          titleSpacing: 0,
          title: OnBar(child: _Title(transfer: _view!.transfer)),
          actions: [
            if (_exporting)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            MoreMenuButton(
              title: l.invTransfers,
              actions: [
                if (ref.allowed(Perm.inventoryExport) && !_exporting)
                  MenuAction(
                    label: l.excelExport,
                    icon: LucideIcons.file_spreadsheet,
                    onSelected: _export,
                  ),
                if (ordering && !editing && !_finishing)
                  MenuAction(
                    label: l.delete,
                    icon: LucideIcons.trash,
                    destructive: true,
                    onSelected: _delete,
                  ),
              ],
            ),
            const SizedBox(width: 4),
          ],
        ),
        // The scaffold's own slot, so a notice floats above the button instead
        // of over it. That slot ignores the keyboard, hence the padding.
        bottomNavigationBar: editing || mine || canEdit
            ? Padding(
                padding: EdgeInsets.only(bottom: keyboard),
                child: editing
                    ? _editBar(view)
                    : mine
                    // Typing needs the room more.
                    ? _bottomBar(view, canEdit: canEdit && keyboard == 0)
                    : _Bar(child: _editButton()),
              )
            : null,
        body: Column(
          children: [
            // Typing needs the room more than the note does. Replaced, not
            // removed, so the list below keeps its place in the column.
            if (keyboard == 0 && (transfer.note ?? '').isNotEmpty)
              _Note(transfer.note!)
            else
              const SizedBox.shrink(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: ProductSearchField(
                      key: ValueKey(step),
                      onChanged: (term) => _search(term, ordering: ordering),
                    ),
                  ),
                  if (ordering && _only == null)
                    _SquareButton(
                      tooltip: l.filters,
                      icon: LucideIcons.sliders_horizontal,
                      count: _filter.activeCount,
                      onPressed: _openFilters,
                    )
                  else if (mine && !ordering && !editing)
                    _SquareButton(
                      tooltip: l.scanBarcode,
                      icon: LucideIcons.scan_barcode,
                      filled: true,
                      onPressed: _finishing ? null : _scan,
                    ),
                ],
              ),
            ),
            if (ordering)
              _orderFilters(view)
            // Like the note: typing needs the room more.
            else if (keyboard == 0 &&
                step != TransferStatus.draft &&
                view.lines.isNotEmpty)
              _lineFilters(view)
            else
              const SizedBox.shrink(),
            _ColumnHeads(
              quantity: _quantityLabel(l, step),
              editable: mine && !_finishing,
            ),
            Expanded(
              child: ordering && _only == null
                  ? _catalog(view, row)
                  : _lines(view, row),
            ),
          ],
        ),
      ),
    );
  }

  /// What is still to do and what does not add up, each a tap away instead of a
  /// scroll through the whole order.
  Widget _lineFilters(TransferOrderView view) {
    final l = context.l;
    final step = view.transfer.status;
    final views = [
      _LineView.all,
      // Nothing is left once it is received.
      if (step.isOpen) _LineView.left,
      _LineView.different,
    ];

    String label(_LineView v) {
      final count = view.lines.where((line) => v.holds(line, step)).length;
      final name = switch (v) {
        _LineView.all => l.all,
        _LineView.left => l.transferLeft,
        _LineView.different => l.transferDifferences,
      };

      return v == _LineView.all || count == 0 ? name : '$name · $count';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: SegmentedSwitch(
        labels: [for (final v in views) label(v)],
        selected: views.indexOf(_lineView),
        onSelect: (i) => _pick(views[i]),
      ),
    );
  }

  Widget _orderFilters(TransferOrderView view) {
    final l = context.l;
    final ordered = _orderedIn(view).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        children: [
          SegmentedSwitch(
            labels: [
              l.transferAllProducts,
              ordered == 0
                  ? l.transferInOrder
                  : '${l.transferInOrder} · $ordered',
            ],
            selected: _only == null ? 0 : 1,
            onSelect: (i) => setState(
              () => _only = i == 0 ? null : _orderedIn(view),
            ),
          ),
          if (_only == null) ...[
            const SizedBox(height: 8),
            SelectPill<String?>(
              title: l.transferReceiverStock,
              expand: true,
              value: _receiverStatus,
              options: [
                SelectOption(value: null, label: l.transferReceiverStock),
                SelectOption(
                  value: 'in',
                  label: '${l.transferReceiver}: ${l.inStock}',
                ),
                SelectOption(
                  value: 'low',
                  label: '${l.transferReceiver}: ${l.lowStock}',
                ),
                SelectOption(
                  value: 'out',
                  label: '${l.transferReceiver}: ${l.outOfStock}',
                ),
                SelectOption(
                  value: 'negative',
                  label:
                      '${l.transferReceiver}: ${l.transferNegativeStock}',
                ),
              ],
              onChanged: (status) =>
                  setState(() => _receiverStatus = status),
            ),
          ],
        ],
      ),
    );
  }

  /// Every product the sender has, a page at a time, with what is ordered of
  /// it. What the sender has none of cannot be sent, so it is not offered; if
  /// it is in the order already, the order's own tab still shows it.
  Widget _catalog(
    TransferOrderView view,
    Widget Function(TransferOrderLine line) row,
  ) {
    final byProduct = {for (final line in view.lines) line.productId: line};
    final filter = _filter.withQuantity(
      min: math.max(1, _filter.minQuantity ?? 1),
      max: _filter.maxQuantity,
    );

    return PagedList<StockOverviewRow>(
      key: ValueKey('$_query|$_receiverStatus|${_filter.key}'),
      fetch: (page) => _repo.transferProducts(
        widget.transferId,
        search: _query,
        senderId: view.transfer.fromLocationId,
        receiverId: view.transfer.toLocationId,
        filter: filter,
        receiverStatus: _receiverStatus,
        page: page,
      ),
      emptyMessage: context.l.transferSenderHasNone,
      emptyIcon: LucideIcons.search,
      separator: (context) =>
          Divider(height: 1, thickness: 1, color: context.c.border),
      itemBuilder: (_, product) => row(
        TransferOrderLine(
          productId: product.productId,
          name: product.name,
          sku: product.sku,
          barcode: product.barcode,
          image: product.image,
          ordered: byProduct[product.productId]?.ordered ?? 0,
          cells: product.cells,
        ),
      ),
    );
  }

  Widget _lines(
    TransferOrderView view,
    Widget Function(TransferOrderLine line) row,
  ) {
    final l = context.l;
    final term = _query.toLowerCase();
    final lines = [
      for (final line in view.lines)
        if ((_only?.contains(line.productId) ?? true) &&
            [
              line.name,
              line.sku,
              line.barcode,
            ].any((field) => field?.toLowerCase().contains(term) ?? false))
          line,
    ];

    return PullRefresh(
      // A quantity that could not be saved stays on screen.
      onRefresh: () async {
        if (await _saver.flush()) await _load();
        _pickAgain();
      },
      child: lines.isEmpty
          ? ListView(
              children: [
                SizedBox(
                  height: 280,
                  child: EmptyState(
                    message: term.isEmpty && _lineView == _LineView.all
                        ? l.transferNoLines
                        : l.noResults,
                    icon: LucideIcons.truck,
                  ),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: lines.length,
              separatorBuilder: (context, _) =>
                  Divider(height: 1, thickness: 1, color: context.c.border),
              itemBuilder: (_, i) => row(lines[i]),
            ),
    );
  }

  Widget _editButton() => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    onPressed: _finishing ? null : _startEdit,
    icon: const Icon(LucideIcons.pencil, size: 20),
    label: Text(context.l.transferEdit),
  );

  /// How much is corrected so far, and the two ways out of it.
  Widget _editBar(TransferOrderView view) {
    final l = context.l;
    final c = context.c;
    final changes = _changes.length;
    // An order cannot be left with nothing in it.
    final empty =
        view.transfer.status == TransferStatus.draft &&
        _orderedIn(view).isEmpty;

    return _Bar(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l.transferChangedCount(changes),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: changes > 0 ? c.primary : c.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 52),
                  ),
                  onPressed: _finishing ? null : _cancelEdit,
                  child: SegmentLabel(l.cancel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 52),
                    disabledBackgroundColor: c.surfaceHover,
                    disabledForegroundColor: c.textMuted,
                  ),
                  onPressed: _finishing || changes == 0 || empty
                      ? null
                      : _saveEdit,
                  child: _finishing
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.primaryForeground,
                          ),
                        )
                      : SegmentLabel(l.save),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(TransferOrderView view, {required bool canEdit}) {
    final l = context.l;
    final c = context.c;
    final step = view.transfer.status;
    final ordered = view.lines.where((line) => line.ordered > 0);
    final entered = view.lines.where((line) => line.entered(step) != null);
    final failed = _saver.error != null;
    final refused = _refused;

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (step != TransferStatus.draft && view.lines.isNotEmpty)
              LinearProgressIndicator(
                value: entered.length / view.lines.length,
                minHeight: 3,
              ),
            // Someone who works at both ends has both buttons.
            if (canEdit)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: _editButton(),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      refused
                          ? l.transferFixRed
                          : failed
                          ? l.transferNotSaved
                          : switch (step) {
                              TransferStatus.draft => l.transferProgressDraft(
                                ordered.length,
                                ordered.fold(
                                  0,
                                  (sum, line) => sum + line.ordered,
                                ),
                              ),
                              TransferStatus.submitted =>
                                l.transferProgressCollected(
                                  entered.length,
                                  view.lines.length,
                                ),
                              _ => l.transferProgressCounted(
                                entered.length,
                                view.lines.length,
                              ),
                            }.replaceAll(' / ', '\u00a0/\u00a0'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: refused || failed ? c.error : c.textSecondary,
                      ),
                    ),
                  ),
                  if (failed)
                    IconButton(
                      tooltip: l.retry,
                      onPressed: _saver.flush,
                      icon: const Icon(LucideIcons.refresh_cw),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 52),
                        disabledBackgroundColor: c.surfaceHover,
                        disabledForegroundColor: c.textMuted,
                      ),
                      onPressed: _finishing || refused || ordered.isEmpty
                          ? null
                          : _finish,
                      child: _finishing
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.primaryForeground,
                              ),
                            )
                          : SegmentLabel(_finishLabel(l, step)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The strip under the list that holds the screen's buttons.
class _Bar extends StatelessWidget {
  const _Bar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: child,
        ),
      ),
    );
  }
}

/// Which lines of a sent order are on screen.
enum _LineView {
  all,

  /// Nobody has entered a number yet.
  left,

  /// Entered, and less or more than it should be: the ones to check again.
  different;

  bool holds(TransferOrderLine line, TransferStatus step) => switch (this) {
    all => true,
    left => line.entered(step) == null,
    different => line.offBy(step) != 0,
  };
}

/// The route, and under it where the transfer stands.
class _Title extends StatelessWidget {
  const _Title({required this.transfer});

  final TransferOrder transfer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final t = transfer;

    Widget branch(String? name) => Flexible(
      child: Text(
        name ?? l.location,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: c.text,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            branch(t.fromLocationName),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Icon(LucideIcons.arrow_right, size: 15, color: c.primary),
            ),
            branch(t.toLocationName),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Flexible(
              flex: 3,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: TransferStatusDot(t.status),
              ),
            ),
            Flexible(
              flex: 2,
              child: Text(
                [
                  '',
                  shortDate(t.createdAt),
                  if ((t.createdBy ?? '').isNotEmpty) t.createdBy!,
                ].join('  ·  '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: c.textMuted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.note);

  final String note;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      width: double.infinity,
      color: c.surfaceHover,
      padding: const EdgeInsets.fromLTRB(16, 7, 16, 7),
      child: Text(
        note,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 13, color: c.textSecondary),
      ),
    );
  }
}

/// The one action beside the search box, as tall as it.
class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.count = 0,
    this.filled = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final int count;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final on = count > 0;

    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(52),
          backgroundColor: filled ? c.primary : c.surfaceHover,
          foregroundColor: filled
              ? c.primaryForeground
              : on
              ? c.primary
              : c.textSecondary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: filled
                ? BorderSide.none
                : BorderSide(color: on ? c.primary : c.border),
          ),
        ),
        icon: Badge(
          isLabelVisible: on,
          label: Text('$count'),
          backgroundColor: c.primary,
          textColor: c.primaryForeground,
          child: Icon(icon, size: 22),
        ),
      ),
    );
  }
}

/// Says once what the numbers on the right are, instead of on every row.
class _ColumnHeads extends StatelessWidget {
  const _ColumnHeads({required this.quantity, required this.editable});

  final String quantity;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final style = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: c.textMuted,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 5, 12, 5),
      decoration: BoxDecoration(
        color: c.surfaceHover,
      ),
      child: Row(
        children: [
          Expanded(child: Text(context.l.products, style: style)),
          SizedBox(
            width: editable ? _Quantity.width : _Quantity.shownWidth,
            child: Text(
              quantity,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

/// A product: what it is, this step's number, and in one line under them what
/// every branch has of it.
class _LineRow extends StatelessWidget {
  const _LineRow({
    super.key,
    required this.line,
    required this.transfer,
    required this.places,
    required this.quantityLabel,
    required this.editable,
    required this.onChanged,
  });

  final TransferOrderLine line;
  final TransferOrder transfer;
  final List<StockLocation> places;
  final String quantityLabel;
  final bool editable;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final step = transfer.status;
    final entered = line.entered(step);
    final tooMany = line.isTooMany(step);
    // Only a warning: the server decides when the step is finished, and the
    // stock shown here may be a moment old.
    final short =
        step == TransferStatus.submitted &&
        (entered ?? 0) > math.max(0, line.availableAt(transfer.fromLocationId));
    final full = line.full(step);
    final difference = line.offBy(step);
    final small = TextStyle(fontSize: 12, height: 1.3, color: c.textMuted);
    final codes = {
      line.sku,
      line.barcode,
    }.where((code) => (code ?? '').isNotEmpty).join(' · ');

    // The two ends by role: the title says which branches they are.
    // They are what the number is decided by; the rest is only for reference.
    bool isEnd(StockLocation place) =>
        place.id == transfer.fromLocationId || place.id == transfer.toLocationId;
    final others = [
      for (final place in places)
        if (!isEnd(place)) _stock(l, place),
    ];
    final stocks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 3),
        Wrap(
          spacing: 14,
          children: [
            for (final place in places)
              if (isEnd(place)) _stock(l, place),
          ],
        ),
        if (others.isNotEmpty) Wrap(spacing: 10, children: others),
      ],
    );

    return ColoredBox(
      color: editable && entered != null
          ? c.primary.withValues(alpha: 0.05)
          : c.card,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProductThumb(
              productId: line.productId,
              path: line.image,
              size: 44,
              zoomable: true,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The whole width: names often differ only at the end.
                  Text(
                    line.name.isEmpty ? line.productId : line.name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (codes.isNotEmpty)
                              Text(
                                codes,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: small,
                              ),
                            if (step != TransferStatus.draft)
                              Wrap(
                                spacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _Fact(l.transferOrdered, '${line.ordered}'),
                                  if (step != TransferStatus.submitted)
                                    _Fact(l.transferSent, '${line.sent ?? 0}'),
                                  if (difference != 0)
                                    Text(
                                      '${l.transferDifference} '
                                      '${difference > 0 ? '+' : ''}$difference',
                                      style: small.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: difference > 0
                                            ? c.success
                                            : c.error,
                                      ),
                                    ),
                                ],
                              ),
                            // Beside the field and its "in full", which leave the
                            // room; a row must not change height under a thumb.
                            if (editable) stocks,
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        children: [
                          _Quantity(
                            label: '$quantityLabel: ${line.name}',
                            value: entered,
                            invalid: tooMany || short,
                            onChanged: editable ? onChanged : null,
                          ),
                          if (editable && full != null && entered != full)
                            _fullButton(l, full),
                        ],
                      ),
                    ],
                  ),
                  if (!editable) stocks,
                  if (tooMany)
                    Text(
                      l.transferErrorMoreThanSent,
                      style: small.copyWith(color: c.error),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stock(L l, StockLocation place) {
    final units = line.availableAt(place.id);
    final role = place.id == transfer.fromLocationId
        ? l.transferSender
        : place.id == transfer.toLocationId
        ? l.transferReceiver
        : null;

    return _Fact(
      // The address after the comma says nothing new.
      role ?? place.name.split(',').first,
      '$units',
      alarm: units <= 0 && role != null,
      quiet: role == null,
      main: role != null,
    );
  }

  Widget _fullButton(L l, int full) => SizedBox(
    width: _Quantity.width,
    child: TextButton(
      onPressed: () {
        HapticFeedback.selectionClick();
        onChanged(full);
      },
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(
          fontFamily: kFontFamily,
          fontFamilyFallback: kFontFallback,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: SegmentLabel('${l.transferFull} · $full'),
    ),
  );
}

/// "Sender 28". The name is what gets cut, never the number.
class _Fact extends StatelessWidget {
  const _Fact(
    this.name,
    this.value, {
    this.alarm = false,
    this.quiet = false,
    this.main = false,
  });

  final String name;
  final String value;

  /// There is none of it.
  final bool alarm;

  /// A branch this transfer does not touch.
  final bool quiet;

  /// One of the two ends: read at arm's length, in a stockroom.
  final bool main;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: main ? 14 : 12,
              fontWeight: main ? FontWeight.w500 : null,
              color: quiet ? c.textMuted : c.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: main
                ? 17
                : quiet
                ? 11.5
                : 13,
            fontWeight: quiet ? FontWeight.w600 : FontWeight.w700,
            color: alarm
                ? c.error
                : quiet
                ? c.textMuted
                : c.text,
          ),
        ),
      ],
    );
  }
}

/// A whole number, or nothing: an empty field is null, not 0. One tap for one
/// more or one less, and the number itself is typed into.
class _Quantity extends StatefulWidget {
  const _Quantity({
    required this.label,
    required this.value,
    required this.invalid,
    required this.onChanged,
  });

  static const width = 128.0;

  /// Of a number that is only shown.
  static const shownWidth = 72.0;

  final String label;
  final int? value;
  final bool invalid;

  /// Null: only shown.
  final ValueChanged<int?>? onChanged;

  @override
  State<_Quantity> createState() => _QuantityState();
}

class _QuantityState extends State<_Quantity> {
  late final _text = TextEditingController(text: _shown);

  String get _shown => widget.value?.toString() ?? '';

  @override
  void didUpdateWidget(_Quantity old) {
    super.didUpdateWidget(old);

    // Changed from outside (a button, a scan, a reload), or capped.
    if (int.tryParse(_text.text) != widget.value) {
      _text.value = TextEditingValue(
        text: _shown,
        selection: TextSelection.collapsed(offset: _shown.length),
      );
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Widget _step(IconData icon, String tooltip, int by) {
    final c = context.c;
    final next = (widget.value ?? 0) + by;
    final able = next >= 0 && next <= kMaxTransferQuantity;

    return Semantics(
      button: true,
      enabled: able,
      label: '$tooltip, ${widget.label}',
      child: InkWell(
        onTap: able
            ? () {
                HapticFeedback.selectionClick();
                widget.onChanged!(next);
              }
            : null,
        child: SizedBox(
          width: 40,
          height: 44,
          child: Icon(icon, size: 20, color: able ? c.primary : c.textDisabled),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final onChanged = widget.onChanged;
    final style = TextStyle(
      fontSize: 16,
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: widget.invalid ? c.error : c.text,
    );

    if (onChanged == null) {
      return SizedBox(
        width: _Quantity.shownWidth,
        child: Text(
          _shown.isEmpty ? '—' : _shown,
          textAlign: TextAlign.center,
          style: style.copyWith(fontSize: 20),
        ),
      );
    }

    return Material(
      color: widget.value == null ? c.surfaceHover : c.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: widget.invalid
            ? BorderSide(color: c.error, width: 1.5)
            : widget.value == null
            ? BorderSide.none
            : BorderSide(color: c.primary, width: 1.5),
      ),
      child: SizedBox(
        width: _Quantity.width,
        child: Row(
          children: [
            _step(LucideIcons.minus, '−1', -1),
            Expanded(
              child: Semantics(
                label: widget.label,
                child: TextField(
                  controller: _text,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(7),
                  ],
                  onTap: () => _text.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _text.text.length,
                  ),
                  onChanged: (text) {
                    final typed = int.tryParse(text);

                    onChanged(
                      typed == null
                          ? null
                          : math.min(typed, kMaxTransferQuantity),
                    );
                  },
                  // Four digits fit at full size; more get smaller, not cut.
                  style: style.copyWith(
                    fontSize: _shown.length > 6
                        ? 11
                        : _shown.length > 4
                        ? 12
                        : 16,
                  ),
                  decoration: const InputDecoration(
                    hintText: '—',
                    filled: false,
                    isCollapsed: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ),
            _step(LucideIcons.plus, '+1', 1),
          ],
        ),
      ),
    );
  }
}
