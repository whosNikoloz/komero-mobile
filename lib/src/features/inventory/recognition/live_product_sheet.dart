import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../data/repositories.dart';
import '../../../l10n_ext.dart';
import '../../../models/inventory.dart';
import '../../../models/product.dart' show discountPercent;
import '../../../widgets/common.dart';

/// What the live camera named, in a sheet over the feed that never closes it.
///
/// Up, the camera stops asking and the operator reads: photos, the price and
/// its discount, and the stock at every branch. Pulled down to [peek], it is a
/// one-line reminder of the last product, and the camera looks for the next.
///
/// [controller] belongs to the pane, which moves the sheet when a new product
/// is named; [onUp] says whether it is up, as the operator drags it.
class LiveProductSheet extends ConsumerStatefulWidget {
  const LiveProductSheet({
    super.key,
    required this.product,
    required this.branches,
    required this.controller,
    required this.peek,
    required this.half,
    required this.onUp,
    this.actionLabel,
    this.onAction,
  });

  final BarcodeLookup product;

  /// By branch; null until it is known.
  final List<ProductLocationStock>? branches;
  final DraggableScrollableController controller;

  /// The pulled-down size, and the one a new product comes up to, as parts
  /// of the pane.
  final double peek;
  final double half;
  final ValueChanged<bool> onUp;

  /// What the screen behind does with a product: count it, add it, pick it.
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Anything taller than this counts as up.
  static const upBy = 0.02;

  @override
  ConsumerState<LiveProductSheet> createState() => _LiveProductSheetState();
}

/// Catalog photos of the last products named, so going back along a shelf
/// does not ask again. Small, as a shelf is.
final _photoCache = <String, List<String>>{};
const _photoCacheSize = 40;

class _LiveProductSheetState extends ConsumerState<LiveProductSheet> {
  /// The catalog photos, once asked for; the ones that came with the product
  /// are shown until then.
  List<String>? _catalog;

  /// It comes up at [LiveProductSheet.half].
  bool _up = true;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  @override
  void didUpdateWidget(LiveProductSheet oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.product.productId != widget.product.productId) {
      _catalog = null;
      _loadPhotos();
    }
  }

  Future<void> _loadPhotos() async {
    final id = widget.product.productId;

    if (_photoCache[id] case final cached?) {
      _catalog = cached;

      return;
    }

    try {
      final images = await ref.read(productRepositoryProvider).images(id);

      images.sort((a, b) {
        if (a.isCover != b.isCover) return a.isCover ? -1 : 1;

        return a.displayOrder.compareTo(b.displayOrder);
      });

      final paths = [for (final i in images) i.imagePath];

      _photoCache.remove(id);
      _photoCache[id] = paths;
      if (_photoCache.length > _photoCacheSize) {
        _photoCache.remove(_photoCache.keys.first);
      }

      if (mounted && id == widget.product.productId) {
        setState(() => _catalog = paths);
      }
    } catch (_) {
      // Not allowed, or no signal: the photos the product came with do.
    }
  }

  List<String> get _photos {
    final p = widget.product;

    return {
      ?p.coverImage,
      ...?_catalog,
      ...p.stockPhotos,
    }.where((path) => path.trim().isNotEmpty).toList();
  }

  bool _onExtent(DraggableScrollableNotification n) {
    final up = n.extent > widget.peek + LiveProductSheet.upBy;

    if (up != _up) {
      _up = up;
      widget.onUp(up);
    }

    return false;
  }

  void _raise() {
    if (widget.controller.isAttached) {
      widget.controller.animateTo(
        widget.half,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return NotificationListener<DraggableScrollableNotification>(
      onNotification: _onExtent,
      child: DraggableScrollableSheet(
        controller: widget.controller,
        initialChildSize: widget.half,
        minChildSize: widget.peek,
        maxChildSize: 0.92,
        snap: true,
        snapSizes: [widget.half],
        builder: (context, scroll) => DecoratedBox(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 16)],
          ),
          child: ListView(
            controller: scroll,
            padding: EdgeInsets.zero,
            children: [_handle(), _head(), ..._body()],
          ),
        ),
      ),
    );
  }

  Widget _handle() => Center(
    child: Container(
      width: 36,
      height: 4,
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      decoration: BoxDecoration(
        color: context.c.textMuted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );

  int get _total =>
      widget.branches?.fold<int>(0, (sum, r) => sum + r.availableQuantity) ??
      widget.product.stockAmount;

  /// What shows when it is pulled down: enough to tell it is still this one.
  Widget _head() {
    final c = context.c;
    final l = context.l;
    final p = widget.product;
    final total = _total;
    final percent = discountPercent(p.price, p.discountPrice);

    return InkWell(
      onTap: _raise,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(
          children: [
            EntityThumb(
              path: (p.coverImage ?? '').isNotEmpty
                  ? p.coverImage
                  : p.stockPhotos.firstOrNull,
              size: 48,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: ProductPriceText(
                          price: p.price,
                          discountPrice: p.discountPrice,
                          fontSize: 15,
                        ),
                      ),
                      if (percent > 0) ...[
                        const SizedBox(width: 6),
                        _badge('-$percent%', c.error),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              total > 0 ? '$total' : l.outOfStock,
              style: TextStyle(
                fontSize: total > 0 ? 18 : 13,
                fontWeight: FontWeight.w700,
                color: total > 0 ? c.text : c.error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
    ),
  );

  List<Widget> _body() {
    final c = context.c;
    final l = context.l;
    final p = widget.product;
    final photos = _photos;
    final details = [if (p.sku.isNotEmpty) p.sku, ...p.variant].join('  ·  ');
    final rows = [...?widget.branches?.where((r) => r.hasRow)]
      ..sort((a, b) => b.availableQuantity.compareTo(a.availableQuantity));

    return [
      Divider(height: 1, color: c.border),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Text(
          p.name,
          style: TextStyle(
            fontSize: 17,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
        ),
      ),
      if (details.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(
            details,
            style: TextStyle(fontSize: 13, color: c.textMuted),
          ),
        ),
      if (photos.isNotEmpty) ...[
        const SizedBox(height: 12),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => showPhotoViewer(context, photos, initialIndex: i),
              child: EntityThumb(path: photos[i], size: 96),
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          l.stockByBranch,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: c.textSecondary,
          ),
        ),
      ),
      const SizedBox(height: 6),
      if (widget.branches == null)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        )
      else if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(
            l.cameraNoBranchStock,
            style: TextStyle(fontSize: 14, color: c.textMuted),
          ),
        )
      else
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    r.locationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: c.text),
                  ),
                ),
                if (r.reservedQuantity > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      '${l.reserved} ${r.reservedQuantity}',
                      style: TextStyle(fontSize: 12, color: c.textMuted),
                    ),
                  ),
                Text(
                  '${r.availableQuantity}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: r.availableQuantity > 0 ? c.text : c.textMuted,
                  ),
                ),
              ],
            ),
          ),
      if (widget.onAction case final action?)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: FilledButton(
            onPressed: action,
            child: Text(widget.actionLabel ?? l.cameraDetails),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Text(
          l.cameraNextHint,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: c.textMuted),
        ),
      ),
    ];
  }
}
