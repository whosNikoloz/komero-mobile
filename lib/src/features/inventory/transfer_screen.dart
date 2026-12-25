import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../models/product.dart';
import '../../widgets/common.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/sheet.dart';
import '../../widgets/select.dart';
import 'product_search_field.dart';
import 'inventory_screen.dart'
    show
        locationsProvider,
        reloadStock,
        selectedLocationProvider,
        transferDestinationsProvider;

/// Move stock between warehouses and shops.
/// `POST api/admin/stock-transfers` takes 1-500 lines, each quantity > 0.
class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  static List<SelectOption<String>> _locationOptions(
    List<StockLocation> locations,
  ) => [
    for (final loc in locations)
      SelectOption(
        value: loc.id,
        label: loc.name,
        icon: loc.kind == StockLocationKind.store
            ? Icons.storefront_outlined
            : Icons.warehouse_outlined,
      ),
  ];

  final _note = TextEditingController();
  final _lines = <({Product product, int quantity})>[];

  String? _from;
  String? _to;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // The branch the rest of inventory is looking at is the one stock is
    // being moved out of — an operator standing in a shop opens this to send
    // something away from it, not to a blank form.
    _from = ref.read(selectedLocationProvider);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addLine() async {
    final product = await showKomeroSheet<Product>(
      context,
      title: context.l.addProduct,
      builder: (_) => const _ProductPicker(),
    );

    if (product == null) return;

    setState(() => _lines.add((product: product, quantity: 1)));
  }

  Future<void> _submit() async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (_from == null || _to == null) return;

    if (_from == _to) {
      messenger.showSnackBar(SnackBar(content: Text(l.sameLocationError)));

      return;
    }

    setState(() => _busy = true);

    try {
      await ref
          .read(locationRepositoryProvider)
          .transfer(
            StockTransferRequest(
              fromLocationId: _from!,
              toLocationId: _to!,
              note: _note.text.trim(),
              lines: _lines
                  .map((e) => (productId: e.product.id, quantity: e.quantity))
                  .toList(),
            ),
          );

      reloadStock(ref);
      ref.invalidate(locationsProvider);

      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(l.transferCreated)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));

      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final locations = ref.watch(locationsProvider);
    final everywhere = ref.watch(transferDestinationsProvider).value;

    final ready = _from != null && _to != null && _lines.isNotEmpty && !_busy;

    return Scaffold(
      appBar: AppBar(title: Text(l.transferStock)),
      body: AsyncView(
        value: locations,
        loading: const SkeletonForm(hasMedia: false, fields: 4),
        onRetry: () => ref.invalidate(locationsProvider),
        data: (locations) {
          final destinations = everywhere ?? locations;
          if (locations.isEmpty || destinations.length < 2) {
            return EmptyState(
              message: l.noResults,
              icon: Icons.warehouse_outlined,
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              SelectField<String>(
                label: l.transferFrom,
                value: _from,
                options: _locationOptions(locations),
                onChanged: (v) => setState(() => _from = v),
              ),
              const SizedBox(height: 12),
              SelectField<String>(
                label: l.transferTo,
                value: _to,
                options: _locationOptions(destinations),
                onChanged: (v) => setState(() => _to = v),
              ),
              const SizedBox(height: 24),
              SectionTitle(
                l.items,
                trailing: TextButton.icon(
                  onPressed: _addLine,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l.addProduct),
                ),
              ),
              if (_lines.isEmpty)
                Panel(
                  child: Text(
                    l.noResults,
                    style: TextStyle(fontSize: 13, color: c.textMuted),
                  ),
                )
              else
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < _lines.length; i++)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: i == _lines.length - 1
                                ? null
                                : Border(bottom: BorderSide(color: c.border)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _lines[i].product.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 13, color: c.text),
                                ),
                              ),
                              IconButton(
                                onPressed: _lines[i].quantity <= 1
                                    ? null
                                    : () => setState(
                                        () => _lines[i] = (
                                          product: _lines[i].product,
                                          quantity: _lines[i].quantity - 1,
                                        ),
                                      ),
                                icon: const Icon(Icons.remove, size: 18),
                              ),
                              Text(
                                '${_lines[i].quantity}',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: c.text,
                                ),
                              ),
                              IconButton(
                                onPressed: () => setState(
                                  () => _lines[i] = (
                                    product: _lines[i].product,
                                    quantity: _lines[i].quantity + 1,
                                  ),
                                ),
                                icon: const Icon(Icons.add, size: 18),
                              ),
                              IconButton(
                                onPressed: () =>
                                    setState(() => _lines.removeAt(i)),
                                icon: Icon(
                                  Icons.close,
                                  size: 18,
                                  color: c.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: _note,
                maxLength: 1000,
                maxLines: 2,
                decoration: InputDecoration(labelText: l.transferNote),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: ready ? _submit : null,
                child: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.primaryForeground,
                        ),
                      )
                    : Text(l.transferStock),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The catalog, a page at a time as it is scrolled, narrowed by the search box.
class _ProductPicker extends ConsumerStatefulWidget {
  const _ProductPicker();

  @override
  ConsumerState<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends ConsumerState<_ProductPicker> {
  final _products = <Product>[];
  Timer? _debounce;
  String _term = '';
  int _page = 0;
  bool _busy = false;
  bool _more = true;
  Object? _error;

  /// Goes up with every new term, so a slow answer to an old one is dropped.
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String term) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || term.trim() == _term) return;

      _term = term.trim();
      _restart();
    });
  }

  void _restart() {
    _asked++;
    _products.clear();
    _page = 0;
    _more = true;
    _busy = false;
    _load();
  }

  Future<void> _load() async {
    if (_busy || !_more) return;

    final asked = _asked;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final found = await ref
          .read(productRepositoryProvider)
          .browse(query: _term, page: _page + 1);

      if (!mounted || asked != _asked) return;

      setState(() {
        _products.addAll(found);
        _page++;
        _more = found.length >= ProductRepository.pageSize;
        _busy = false;
      });
    } on ApiException catch (e) {
      if (!mounted || asked != _asked) return;

      setState(() {
        _busy = false;
        // Scrolling must not ask again and again; what is loaded stays.
        _more = false;
        // 404 is "nothing matches", not a failure.
        _error = e.status == 404 ? null : e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Column(
        children: [
          // No autofocus: the keyboard would cover the list this opens on.
          ProductSearchField(busy: _busy, onChanged: _search),
          const SizedBox(height: 12),
          Expanded(
            child: switch (_error) {
              final error? when _products.isEmpty => ErrorState(
                error: error,
                onRetry: _restart,
              ),
              _ when _products.isEmpty && _busy => const SkeletonList(
                hasThumb: true,
              ),
              _ when _products.isEmpty => EmptyState(
                message: l.noResults,
                icon: Icons.search,
              ),
              _ => NotificationListener<ScrollNotification>(
                onNotification: (scroll) {
                  if (scroll.metrics.extentAfter < 400) _load();

                  return false;
                },
                child: ListView.separated(
                  itemCount: _products.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) => ListTile(
                    leading: EntityThumb(
                      path: _products[i].coverImage,
                      size: 40,
                    ),
                    title: Text(
                      _products[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: _products[i].sku == null
                        ? null
                        : Text(_products[i].sku!),
                    onTap: () => Navigator.pop(context, _products[i]),
                  ),
                ),
              ),
            },
          ),
        ],
      ),
    );
  }
}
