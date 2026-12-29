import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories.dart';
import '../../../l10n_ext.dart';
import '../../../models/inventory.dart';
import '../../../models/product.dart';
import '../../../widgets/common.dart';
import '../../../widgets/sheet.dart';
import '../../../widgets/skeleton.dart';
import '../product_search_field.dart';
import 'product_tile.dart';

/// Finds one product by typing, when the camera could not name it. Null when
/// closed without a choice.
Future<BarcodeLookup?> findProductSheet(BuildContext context) =>
    showKomeroSheet<BarcodeLookup>(
      context,
      title: context.l.searchByName,
      builder: (_) => const _FindProduct(),
    );

class _FindProduct extends ConsumerStatefulWidget {
  const _FindProduct();

  @override
  ConsumerState<_FindProduct> createState() => _FindProductState();
}

class _FindProductState extends ConsumerState<_FindProduct> {
  Timer? _debounce;
  String _term = '';
  List<Product>? _found;
  Object? _error;
  bool _busy = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _term = value.trim();

    if (_term.length < 2) {
      setState(() {
        _found = null;
        _error = null;
        _busy = false;
      });

      return;
    }

    _debounce = Timer(const Duration(milliseconds: 250), _search);
  }

  Future<void> _search() async {
    final term = _term;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final found = await ref
          .read(productRepositoryProvider)
          .browse(query: term);

      if (mounted && term == _term) setState(() => _found = found);
    } catch (e) {
      if (mounted && term == _term) setState(() => _error = e);
    } finally {
      if (mounted && term == _term) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProductSearchField(onChanged: _onChanged, autofocus: true, busy: _busy),
        const SizedBox(height: 12),
        if (_error case final error?)
          ErrorState(error: error, onRetry: _search)
        else if (found == null)
          _busy ? const SkeletonList(rows: 3) : const SizedBox(height: 80)
        else if (found.isEmpty)
          EmptyState(
            message: context.l.noResults,
            icon: LucideIcons.search_x,
          )
        else
          for (final p in found)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ProductTile(
                product: _lookup(p),
                onTap: () => Navigator.pop(context, _lookup(p)),
              ),
            ),
      ],
    );
  }

  static BarcodeLookup _lookup(Product p) => BarcodeLookup(
    productId: p.id,
    name: p.name,
    sku: p.sku ?? '',
    price: p.price,
    discountPrice: p.discountPrice,
    stockAmount: p.stockQuantity ?? 0,
    packQuantity: 1,
    matchedBy: 'name',
    coverImage: p.coverImage,
    isActive: p.isActive,
  );
}
