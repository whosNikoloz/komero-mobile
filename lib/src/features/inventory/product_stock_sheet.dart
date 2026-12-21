import 'dart:async';

import 'package:dio/dio.dart' show MultipartFile;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import '../products/product_edit_screen.dart';
import 'movements_screen.dart';
import 'stock_adjust_sheet.dart';

/// What one product has, branch by branch — the mobile answer to the web
/// stock table's row of columns, which does not fit on a phone.
///
/// Opened from a balances row, and from a scan — which is the question the
/// shop floor actually asks: what is this, and how many of it are where. It
/// reads first (the units per branch, what is reserved), and offers the two
/// things an operator does next: change the number at one branch, or look at
/// why it is what it is.
///
/// [sku], [price] and [image] are what a scan already knows about the product;
/// they draw the identification line, so the operator can see they scanned the
/// right box before reading any number. A balances row leaves them out — the
/// product is the row they just tapped.
Future<void> showProductStockSheet(
  BuildContext context, {
  required String productId,
  required String productName,
  required bool canManage,
  String? sku,
  num? price,
  num? discountPrice,
  String? image,
  int packQuantity = 1,
}) {
  // A scan draws its own identification block (picture, name, SKU), so the
  // sheet's subtitle would print the name a second line above it.
  // With products permission the sheet draws the block too, so the photo
  // and the edit button are always one tap away.
  final identified = sku != null || image != null || canManage;

  return showKomeroSheet<void>(
    context,
    title: context.l.stockByBranch,
    subtitle: identified ? null : productName,
    builder: (_) => _ProductStockSheet(
      productId: productId,
      productName: productName,
      canManage: canManage,
      sku: sku,
      price: price,
      discountPrice: discountPrice,
      image: image,
      packQuantity: packQuantity,
    ),
    actions: [
      Builder(
        builder: (sheetContext) => OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(sheetContext);
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MovementsScreen(
                  productId: productId,
                  productName: productName,
                ),
              ),
            );
          },
          icon: const Icon(Icons.history, size: 18),
          label: Text(context.l.invMovements),
        ),
      ),
    ],
  );
}

class _ProductStockSheet extends ConsumerStatefulWidget {
  const _ProductStockSheet({
    required this.productId,
    required this.productName,
    required this.canManage,
    required this.sku,
    required this.price,
    required this.discountPrice,
    required this.image,
    required this.packQuantity,
  });

  final String productId;
  final String productName;
  final bool canManage;
  final String? sku;
  final num? price;
  final num? discountPrice;
  final String? image;

  /// One scan of this code stands for this many units — the adjust sheet
  /// opens with it so a case is not counted as a single.
  final int packQuantity;

  @override
  ConsumerState<_ProductStockSheet> createState() => _ProductStockSheetState();
}

class _ProductStockSheetState extends ConsumerState<_ProductStockSheet> {
  List<ProductLocationStock>? _rows;
  Object? _error;
  StreamSubscription<List<ProductLocationStock>>? _sub;

  /// The cover shown in the block; replaced by a photo added from here.
  late String? _image = widget.image;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Camera or library, then straight up to the product — the scanned box is
  /// in the operator's hand, which is the best moment to photograph it.
  Future<void> _addPhoto() async {
    final l = context.l;

    final fromCamera = await showKomeroSheet<bool>(
      context,
      title: l.addPhoto,
      builder: (sheetContext) => Column(
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l.takePhoto),
            onTap: () => Navigator.of(sheetContext).pop(true),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l.chooseFromLibrary),
            onTap: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );

    if (fromCamera == null || !mounted) return;

    final picked = await ImagePicker().pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2000,
      imageQuality: 85,
    );

    if (picked == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);

    setState(() => _uploading = true);

    try {
      final images = await ref
          .read(productRepositoryProvider)
          .uploadImages(
            productId: widget.productId,
            files: [
              await MultipartFile.fromFile(picked.path, filename: picked.name),
            ],
            // Becomes the cover only when the product has none yet.
            coverIndex: (_image ?? '').isEmpty ? 0 : null,
          );

      if (!mounted) return;

      final cover =
          images.where((i) => i.isCover).firstOrNull ?? images.lastOrNull;

      setState(() {
        if ((_image ?? '').isEmpty && cover != null) _image = cover.imagePath;
      });

      messenger.showSnackBar(SnackBar(content: Text(l.photoAdded)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.somethingWentWrong)));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductEditScreen(productId: widget.productId),
      ),
    );

    if (mounted) _load(fresh: true);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Cached-then-fresh on open: scanning the same shelf twice in a morning is
  /// the normal case, and the second scan should not wait on a round trip to
  /// say what the first one said. After a write it reads fresh only — showing
  /// the number the operator just replaced, even for a moment, would read as
  /// the write having failed.
  void _load({bool fresh = false}) {
    _sub?.cancel();

    final repo = ref.read(locationRepositoryProvider);
    final rows = fresh
        ? repo.forProduct(widget.productId).asStream()
        : repo.forProductLive(widget.productId);

    _sub = rows.listen(
      (value) {
        if (!mounted) return;

        setState(() {
          _rows = value;
          _error = null;
        });
      },
      onError: (Object e) {
        if (mounted && _rows == null) setState(() => _error = e);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    if (_error case final error?) {
      return ErrorState(error: error, onRetry: _load);
    }

    final rows = _rows;

    if (rows == null) return const SkeletonList(hasThumb: false, rows: 3);

    // A location that never held the product is noise on a phone; it goes to
    // the bottom rather than between two branches that do hold it.
    final sorted = [...rows]
      ..sort((a, b) {
        if (a.hasRow != b.hasRow) return a.hasRow ? -1 : 1;

        return b.availableQuantity.compareTo(a.availableQuantity);
      });

    final total = rows.fold<int>(0, (sum, r) => sum + r.availableQuantity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.sku != null || widget.image != null || widget.canManage) ...[
          Row(
            children: [
              GestureDetector(
                onTap: widget.canManage && !_uploading ? _addPhoto : null,
                child: Stack(
                  children: [
                    EntityThumb(path: _image, size: 64),
                    if (_uploading)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black38,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      )
                    else if (widget.canManage)
                      Positioned(
                        right: 3,
                        bottom: 3,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: c.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            (_image ?? '').isEmpty
                                ? Icons.add_a_photo_outlined
                                : Icons.add_rounded,
                            size: 13,
                            color: c.primaryForeground,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.productName,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Builder(
                      builder: (_) {
                        final rest = [
                          if ((widget.sku ?? '').isNotEmpty) widget.sku!,
                          if (widget.packQuantity > 1)
                            l.packQuantityNote(widget.packQuantity),
                        ].join('  ·  ');
                        final style = TextStyle(
                          fontSize: 11.5,
                          color: c.textMuted,
                        );

                        return Row(
                          children: [
                            if (widget.price case final value?) ...[
                              Flexible(
                                child: ProductPriceText(
                                  price: value,
                                  discountPrice: widget.discountPrice,
                                  fontSize: 11.5,
                                  color: c.textMuted,
                                ),
                              ),
                              if (rest.isNotEmpty)
                                Text('  ·  ', style: style),
                            ],
                            if (rest.isNotEmpty)
                              Flexible(
                                child: Text(
                                  rest,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: style,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.canManage) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _uploading ? null : _addPhoto,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: Text(l.addPhoto),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _edit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(l.editProduct),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Text(
              '$total',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1,
                color: c.text,
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l.available,
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final row in sorted)
          _BranchRow(
            row: row,
            onAdjust: widget.canManage
                ? () async {
                    await showStockAdjustSheet(
                      context,
                      productId: widget.productId,
                      productName: widget.productName,
                      currentQuantity: row.quantity,
                      locationId: row.locationId,
                      packQuantity: widget.packQuantity,
                    );

                    if (mounted) _load(fresh: true);
                  }
                : null,
          ),
      ],
    );
  }
}

class _BranchRow extends StatelessWidget {
  const _BranchRow({required this.row, required this.onAdjust});

  final ProductLocationStock row;
  final VoidCallback? onAdjust;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    final detail = [
      l.locationKindLabel(row.kind),
      if (row.isWebSource) l.webShopSource,
      if (!row.hasRow) l.notStockedHere,
      if (row.reservedQuantity > 0) '${l.reserved} ${row.reservedQuantity}',
    ].join('  ·  ');

    return InkWell(
      onTap: onAdjust,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.locationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: row.hasRow ? c.text : c.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${row.availableQuantity}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: row.availableQuantity <= 0 ? c.textDisabled : c.text,
              ),
            ),
            if (onAdjust != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(Icons.edit_outlined, size: 16, color: c.textMuted),
              ),
          ],
        ),
      ),
    );
  }
}
