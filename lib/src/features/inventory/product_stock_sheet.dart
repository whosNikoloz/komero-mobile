import 'dart:async';

import 'package:dio/dio.dart' show MultipartFile;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/net/api_client.dart';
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
import '../auth/access.dart';
import '../../models/perm.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;

/// What one product has, branch by branch — the mobile answer to the web
/// stock table's row of columns, which does not fit on a phone.
///
/// Opened from a balances row, and from a scan — which is the question the
/// shop floor actually asks: what is this, and how many of it are where. It
/// reads first (the units per branch, what is reserved), and offers the two
/// things an operator does next: change the number at one branch, or look at
/// why it is what it is.
///
/// [stockPhotos] are the staff-only shelf pictures a scan already carries; the
/// sheet reads the product's own set when it was opened from a balances row
/// instead. They are shown next to the web images, badged, and never reach the
/// shop.
///
/// [sku], [price] and [image] are what a scan already knows about the product;
/// they draw the identification line, so the operator can see they scanned the
/// right box before reading any number. A balances row leaves them out — the
/// product is the row they just tapped.
Future<void> showProductStockSheet(
  BuildContext context, {
  required String productId,
  required String productName,
  String? sku,
  num? price,
  num? discountPrice,
  String? image,
  List<String> stockPhotos = const [],
  int packQuantity = 1,
}) {
  // A scan draws its own identification block (picture, name, SKU), so the
  // sheet's subtitle would print the name a second line above it.
  // With products permission the sheet draws the block too, so the photo
  // and the edit button are always one tap away.
  final me = ProviderScope.containerOf(context).read(meProvider).value;
  final identified =
      sku != null ||
      image != null ||
      (me?.can(Perm.productsPhotos) ?? false) ||
      (me?.can(Perm.productsEdit) ?? false);

  return showKomeroSheet<void>(
    context,
    title: context.l.stockByBranch,
    subtitle: identified ? null : productName,
    builder: (_) => _ProductStockSheet(
      productId: productId,
      productName: productName,
      sku: sku,
      price: price,
      discountPrice: discountPrice,
      image: image,
      stockPhotos: stockPhotos,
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
    required this.sku,
    required this.price,
    required this.discountPrice,
    required this.image,
    required this.stockPhotos,
    required this.packQuantity,
  });

  final String productId;
  final String productName;
  final String? sku;
  final num? price;
  final num? discountPrice;
  final String? image;

  /// Shelf pictures the scan already carried, if any.
  final List<String> stockPhotos;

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

  /// Staff-only shelf pictures. The scan carries them; a balances row does
  /// not, so the sheet asks for them itself — and re-reads them after an
  /// upload, which answers with the product's whole set.
  late List<String> _stockPhotos = [...widget.stockPhotos];
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();

    // Only with the permission the stock-photo routes require; without it the
    // request is a guaranteed 403.
    if (_stockPhotos.isEmpty && ref.allowedNow(Perm.productsPhotos)) _loadStockPhotos();
  }

  Future<void> _loadStockPhotos() async {
    try {
      final photos = await ref
          .read(stockPhotoRepositoryProvider)
          .forProduct(widget.productId);

      if (mounted) {
        setState(() => _stockPhotos = [for (final p in photos) p.url]);
      }
    } catch (_) {
      // A missing shelf picture is not worth an error on a stock sheet.
    }
  }

  /// A photo, straight up to the product — the scanned box is in the
  /// operator's hand, which is the best moment to photograph it.
  ///
  /// Asks what the picture is for first. A snapshot taken in a warehouse is
  /// almost always a shelf picture, so stock is offered first and the web shop
  /// is the deliberate choice; that is what keeps warehouse photos out of the
  /// storefront.
  Future<void> _addPhoto() async {
    final l = context.l;

    final forStock = await showKomeroSheet<bool>(
      context,
      title: l.addPhoto,
      builder: (sheetContext) => Column(
        children: [
          ListTile(
            leading: const Icon(Icons.inventory_2_outlined),
            title: Text(l.stockPhoto),
            subtitle: Text(l.stockPhotoHint),
            onTap: () => Navigator.of(sheetContext).pop(true),
          ),
          ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: Text(l.shopPhoto),
            subtitle: Text(l.shopPhotoHint),
            onTap: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );

    if (forStock == null || !mounted) return;

    final fromCamera = await showKomeroSheet<bool>(
      context,
      title: forStock ? l.stockPhoto : l.shopPhoto,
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
      maxWidth: kPhotoMaxSide,
      maxHeight: kPhotoMaxSide,
      imageQuality: kPhotoQuality,
    );

    if (picked == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);

    setState(() => _uploading = true);

    try {
      final file = await MultipartFile.fromFile(
        picked.path,
        filename: picked.name,
      );

      if (forStock) {
        final photos = await ref
            .read(stockPhotoRepositoryProvider)
            .upload(productId: widget.productId, files: [file]);

        if (!mounted) return;

        setState(() => _stockPhotos = [for (final photo in photos) photo.url]);
      } else {
        final images = await ref
            .read(productRepositoryProvider)
            .uploadImages(
              productId: widget.productId,
              files: [file],
              // Becomes the cover only when the product has none yet.
              coverIndex: (_image ?? '').isEmpty ? 0 : null,
            );

        if (!mounted) return;

        final cover =
            images.where((i) => i.isCover).firstOrNull ?? images.lastOrNull;

        setState(() {
          if ((_image ?? '').isEmpty && cover != null) _image = cover.imagePath;
        });
      }

      messenger.showSnackBar(SnackBar(content: Text(l.photoAdded)));
    } on ApiException catch (e) {
      // The per-product cap comes back as a 400 with a message worth reading.
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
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
    final mayPhotos = ref.allowed(Perm.productsPhotos);
    final mayEdit = ref.allowed(Perm.productsEdit);

    // The web cover identifies the product; a shelf picture is the fallback,
    // never the cover itself.
    final main = (_image ?? '').isNotEmpty ? _image : _stockPhotos.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.sku != null ||
            widget.image != null ||
            mayPhotos ||
            mayEdit ||
            _stockPhotos.isNotEmpty) ...[
          Row(
            children: [
              GestureDetector(
                onTap: mayPhotos && !_uploading ? _addPhoto : null,
                child: Stack(
                  children: [
                    // Stands in for a product with no web image, which is the
                    // normal case for something only the warehouse sees.
                    EntityThumb(path: main, size: 64),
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
                    else if (mayPhotos)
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
                            (main ?? '').isEmpty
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
          // Every picture of this product, web first, then the shelf ones —
          // tap one to see it at full size. One alone is already on screen as
          // the thumbnail above.
          if (((_image ?? '').isEmpty ? 0 : 1) + _stockPhotos.length > 1) ...[
            const SizedBox(height: 12),
            ProductPhotoStrip(
              shopImages: [if ((_image ?? '').isNotEmpty) _image!],
              stockPhotos: _stockPhotos,
            ),
          ],
          if (mayPhotos || mayEdit) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (mayPhotos)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _uploading ? null : _addPhoto,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: Text(l.addPhoto),
                  ),
                ),
                if (mayPhotos && mayEdit) const SizedBox(width: 10),
                if (mayEdit)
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
            onAdjust: ref.allowed(Perm.inventoryAdjust)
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
