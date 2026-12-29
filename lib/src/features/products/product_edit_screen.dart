import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/net/api_client.dart';
import '../../core/rich_text.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/product.dart';
import '../../widgets/common.dart';
import '../../widgets/editor.dart';
import '../../widgets/translations_sheet.dart';
import '../../widgets/pull_to_preview.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/rich_editor.dart';
import '../../widgets/sheet.dart';
import 'products_screen.dart' show productListProvider;
import '../../widgets/select.dart';
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';
import '../../widgets/product_thumb.dart';

final _productProvider = FutureProvider.family<Product, String>(
  (ref, id) => ref.watch(productRepositoryProvider).byId(id),
);

/// Create or edit one product, photos included.
///
/// Images go up through `POST Product/images` (multipart: `id`, repeated
/// `files`, optional `coverIndex`), which needs the product to exist — so on
/// create the product is saved first and the photos follow.
class ProductEditScreen extends ConsumerWidget {
  const ProductEditScreen({super.key, this.productId});

  final String? productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (productId == null) return const _ProductForm();

    return AsyncView(
      value: ref.watch(_productProvider(productId!)),
      onRetry: () => ref.invalidate(_productProvider(productId!)),
      loading: Scaffold(appBar: AppBar(), body: const SkeletonForm()),
      data: (product) => _ProductForm(existing: product),
    );
  }
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({this.existing});

  final Product? existing;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _sku = TextEditingController();
  final _price = TextEditingController();
  final _salePrice = TextEditingController();
  final _shortDescription = TextEditingController();
  final _initialStock = TextEditingController();
  final _slug = TextEditingController();
  final _metaTitle = TextEditingController();
  final _metaDescription = TextEditingController();
  final _metaKeywords = TextEditingController();
  final _gtin = TextEditingController();
  final _mpn = TextEditingController();
  final _canonical = TextEditingController();
  bool _isIndexable = true;

  final _newPhotos = <XFile>[];

  /// The product's uploaded photos, kept here so a long-press delete can take
  /// one out of the strip without reloading the screen.
  late List<ProductImage> _images = [...?widget.existing?.images]
    ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
  final _deletedImageIds = <String>{};
  bool _deletingImage = false;

  /// The product's staff-only shelf pictures. They are not part of the product
  /// record, so every change here goes straight to the server and Save has
  /// nothing to do with them. Null until they have been read.
  List<StockPhoto>? _stockPhotos;
  bool _stockPhotoBusy = false;

  /// Photos were dragged into a new order; it goes up with Save.
  bool _orderChanged = false;

  /// The long description is HTML all the way through this screen: the rich
  /// editor reads it and hands it back, so nothing has to be re-rendered on
  /// save and a description laid out on the web keeps whatever this editor
  /// does not understand.
  String? _descriptionHtml;

  /// The short one is a line of summary, edited as text. Its original markup
  /// is kept so an untouched value is sent back byte for byte rather than
  /// re-rendered by a screen that never meant to change it.
  String? _shortDescriptionHtml;

  String? _categoryId;
  String? _brandId;
  ProductCondition _condition = ProductCondition.isNew;
  bool _isActive = true;
  bool _isNewArrival = false;
  bool _isLiquidated = false;
  bool _isComingSoon = false;
  bool _continueSelling = false;
  bool _busy = false;
  String? _status;

  /// The record's other languages, sent back whole. Starts as whatever the
  /// product already carries, so a product translated on the web keeps its
  /// translations when saved from the phone.
  EntityTranslations _translations = {};

  /// Which language the translatable fields below are showing. Null is the
  /// store's own language, i.e. the product's own columns.
  String? _locale;

  /// The store-language values, parked here while the form shows a
  /// translation, and put back when it returns. Doubles as the "what a
  /// shopper sees instead" hint under each translated field.
  Map<String, String>? _parked;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();

    final p = widget.existing;

    if (p == null) return;

    _loadStockPhotos();

    _name.text = p.name;
    _sku.text = p.sku ?? '';
    _price.text = '${p.price}';
    _salePrice.text = p.discountPrice == null ? '' : '${p.discountPrice}';
    // Both are stored as HTML. See core/rich_text.dart.
    _shortDescriptionHtml = p.shortDescription;
    _descriptionHtml = p.description;
    _shortDescription.text = htmlToPlainText(p.shortDescription);
    _categoryId = p.category?.id.isEmpty == true ? null : p.category?.id;
    _brandId = p.brand?.id.isEmpty == true ? null : p.brand?.id;
    _condition = p.condition;
    _isActive = p.isActive;
    _isNewArrival = p.isNewArrival;
    _isLiquidated = p.isLiquidated;
    _isComingSoon = p.isComingSoon;
    _continueSelling = p.continueSellingWhenOutOfStock;
    _slug.text = p.slug ?? '';
    _metaTitle.text = p.metaTitle ?? '';
    _metaDescription.text = p.metaDescription ?? '';
    _metaKeywords.text = p.metaKeywords ?? '';
    _gtin.text = p.gtin ?? '';
    _mpn.text = p.mpn ?? '';
    _canonical.text = p.canonicalOverride ?? '';
    _translations = translationsFromRaw(p.raw['translations']);
    _isIndexable = p.isIndexable;
  }

  @override
  void dispose() {
    _name.dispose();
    _sku.dispose();
    _price.dispose();
    _salePrice.dispose();
    _shortDescription.dispose();
    _initialStock.dispose();
    _slug.dispose();
    _metaTitle.dispose();
    _metaDescription.dispose();
    _metaKeywords.dispose();
    _gtin.dispose();
    _mpn.dispose();
    _canonical.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos({required bool fromCamera}) async {
    final picker = ImagePicker();

    final picked = fromCamera
        ? [
            ?await picker.pickImage(
              source: ImageSource.camera,
              // Phone cameras produce 4-8MB frames; the storefront never shows
              // them larger than this and the upload is on mobile data.
              maxWidth: kPhotoMaxSide,
              maxHeight: kPhotoMaxSide,
              imageQuality: kPhotoQuality,
            ),
          ]
        : await picker.pickMultiImage(
            maxWidth: kPhotoMaxSide,
            maxHeight: kPhotoMaxSide,
            imageQuality: kPhotoQuality,
          );

    if (picked.isEmpty) return;

    setState(() => _newPhotos.addAll(picked));
  }

  /// What to send for a field the operator saw as text and the API stores as
  /// markup: the original HTML when the text is still what that HTML says,
  /// otherwise the edited text rendered back into paragraphs.
  String? _markup(String text, String? originalHtml) {
    if (text.trim().isEmpty) return null;

    if (originalHtml != null && text == htmlToPlainText(originalHtml)) {
      return originalHtml;
    }

    return plainTextToHtml(text);
  }

  static String? _trimmed(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    // The product's own columns are the store language's text, so a save
    // started while a translation is on screen puts that translation away
    // and comes back to the default first.
    _switchLocale(null);

    if (!_form.currentState!.validate()) return;

    final l = context.l;

    if (_categoryId == null || _brandId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_categoryId == null ? l.pickCategory : l.pickBrand),
        ),
      );

      return;
    }

    setState(() {
      _busy = true;
      _status = null;
    });

    final repo = ref.read(productRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      final draft = Product(
        // The backend takes an all-zero id as "create".
        id: widget.existing?.id ?? '00000000-0000-0000-0000-000000000000',
        name: _name.text.trim(),
        price: num.parse(_price.text.trim()),
        status: StockStatus.inStock,
        condition: _condition,
        sku: _sku.text.trim().isEmpty ? null : _sku.text.trim(),
        discountPrice: _salePrice.text.trim().isEmpty
            ? null
            : num.tryParse(_salePrice.text.trim()),
        shortDescription: _markup(
          _shortDescription.text,
          _shortDescriptionHtml,
        ),
        description: _descriptionHtml?.trim().isEmpty ?? true
            ? null
            : _descriptionHtml,
        isActive: _isActive,
        isNewArrival: _isNewArrival,
        isLiquidated: _isLiquidated,
        isComingSoon: _isComingSoon,
        continueSellingWhenOutOfStock: _continueSelling,
        // Everything the phone has no editor for — facets, Subscribe & Save,
        // rail sections — rides along in here and goes back unchanged.
        raw: widget.existing?.raw ?? const {},
        slug: _trimmed(_slug),
        metaTitle: _trimmed(_metaTitle),
        metaDescription: _trimmed(_metaDescription),
        metaKeywords: _trimmed(_metaKeywords),
        gtin: _trimmed(_gtin),
        mpn: _trimmed(_mpn),
        isIndexable: _isIndexable,
        canonicalOverride: _trimmed(_canonical),
      );

      final body = {
        ...draft.toRequestJson(
          brandId: _brandId!,
          categoryId: _categoryId!,
          initialStock: _isNew && _initialStock.text.trim().isNotEmpty
              ? int.tryParse(_initialStock.text.trim())
              : null,
        ),
        'translations': _translations,
      };

      // The update sends the whole record back: the photos go in the order
      // the strip shows, without any deleted here, so neither a drag nor a
      // delete is undone by Save.
      if ((_orderChanged || _deletedImageIds.isNotEmpty) && !_isNew) {
        final rawById = {
          for (final i in (body['images'] as List?) ?? const [])
            if (i is Map) '${i['id']}': i.cast<String, dynamic>(),
        };

        body['images'] = [
          for (var n = 0; n < _images.length; n++)
            {
              ...?rawById[_images[n].id],
              'id': _images[n].id,
              'productId': _images[n].productId,
              'imagePath': _images[n].imagePath,
              'isCover': _images[n].isCover,
              'displayOrder': n,
            },
        ];
      }

      final String productId;

      if (_isNew) {
        productId = await repo.create(body);
      } else {
        await repo.update(body);
        productId = widget.existing!.id;
      }

      if (_newPhotos.isNotEmpty) {
        setState(() => _status = l.uploadingPhotos);

        await repo.uploadImages(
          productId: productId,
          files: [
            for (final photo in _newPhotos)
              await MultipartFile.fromFile(photo.path, filename: photo.name),
          ],
          // First photo becomes the cover only when there is no cover yet.
          coverIndex: _images.isEmpty ? 0 : null,
        );
      }

      // The update endpoint may ignore photo order; check, and say so
      // instead of letting the operator believe it stuck.
      var orderSaved = true;

      if (_orderChanged && !_isNew) {
        try {
          final saved = await repo.images(productId)
            ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
          final want = _images.map((i) => i.id).toList();
          final got = saved.map((i) => i.id).where(want.contains).toList();

          orderSaved = listEquals(want, got);
        } catch (_) {}
      }

      ref.invalidate(productListProvider);

      if (!_isNew) ref.invalidate(_productProvider(productId));

      if (!orderSaved) {
        messenger.showSnackBar(SnackBar(content: Text(l.photoOrderNotSaved)));
      }

      navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text(_isNew ? l.productCreated : l.productSaved)),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));

      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
        });
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));

      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
        });
      }
    }
  }

  // ───────────────────────────────────────────────── stock photos

  Future<void> _loadStockPhotos() async {
    final productId = widget.existing?.id;

    if (productId == null) return;

    try {
      final photos = await ref
          .read(stockPhotoRepositoryProvider)
          .forProduct(productId);

      if (mounted) setState(() => _stockPhotos = photos);
    } catch (_) {
      // The rest of the form is still editable without them.
      if (mounted) setState(() => _stockPhotos = const []);
    }
  }

  /// A shelf picture, straight to the server — no Save involved, the same way
  /// the cover flag and a photo delete already work.
  Future<void> _addStockPhoto() async {
    final l = context.l;
    final productId = widget.existing?.id;

    if (productId == null || _stockPhotoBusy) return;

    final fromCamera = await showKomeroSheet<bool>(
      context,
      title: l.stockPhoto,
      builder: (sheetContext) => Column(
        children: [
          ListTile(
            leading: const Icon(LucideIcons.camera),
            title: Text(l.takePhoto),
            onTap: () => Navigator.of(sheetContext).pop(true),
          ),
          ListTile(
            leading: const Icon(LucideIcons.images),
            title: Text(l.chooseFromLibrary),
            onTap: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );

    if (fromCamera == null || !mounted) return;

    final picker = ImagePicker();
    final picked = fromCamera
        ? [
            ?await picker.pickImage(
              source: ImageSource.camera,
              maxWidth: kPhotoMaxSide,
              maxHeight: kPhotoMaxSide,
              imageQuality: kPhotoQuality,
            ),
          ]
        : await picker.pickMultiImage(
            maxWidth: kPhotoMaxSide,
            maxHeight: kPhotoMaxSide,
            imageQuality: kPhotoQuality,
          );

    if (picked.isEmpty || !mounted) return;

    await _runStockPhotoWrite(
      (repo) async => repo.upload(
        productId: productId,
        files: [
          for (final photo in picked)
            await MultipartFile.fromFile(photo.path, filename: photo.name),
        ],
      ),
      message: l.photoAdded,
    );
  }

  /// Tap on a stock photo: look at it, show it first, or delete it.
  Future<void> _stockPhotoOptions(StockPhoto photo) async {
    final l = context.l;
    final c = context.c;
    final photos = _stockPhotos ?? const [];
    final isFirst = photos.firstOrNull?.id == photo.id;

    final action = await showKomeroSheet<String>(
      context,
      title: l.stockPhoto,
      builder: (sheetContext) => Column(
        children: [
          ListTile(
            leading: const Icon(LucideIcons.zoom_in),
            title: Text(l.viewPhoto),
            onTap: () => Navigator.of(sheetContext).pop('view'),
          ),
          if (!isFirst)
            ListTile(
              leading: const Icon(LucideIcons.star),
              title: Text(l.showFirst),
              onTap: () => Navigator.of(sheetContext).pop('first'),
            ),
          ListTile(
            leading: Icon(LucideIcons.trash, color: c.error),
            title: Text(l.delete, style: TextStyle(color: c.error)),
            onTap: () => Navigator.of(sheetContext).pop('delete'),
          ),
        ],
      ),
    );

    if (!mounted || action == null) return;

    final productId = widget.existing!.id;

    switch (action) {
      case 'view':
        await showPhotoViewer(
          context,
          [for (final p in photos) p.url],
          initialIndex: photos.indexOf(photo),
        );
      case 'first':
        await _runStockPhotoWrite(
          (repo) async {
            await repo.makeFirst(productId, photo.id);

            return repo.forProduct(productId);
          },
          message: l.photoShownFirst,
        );
      case 'delete':
        if (!await confirmSheet(
          context,
          title: l.deleteStockPhotoConfirm,
          confirmLabel: l.delete,
          destructive: true,
        )) {
          return;
        }

        await _runStockPhotoWrite(
          (repo) async {
            await repo.delete(productId, photo.id);

            return repo.forProduct(productId);
          },
          message: l.photoDeleted,
        );
    }
  }

  /// One write, one spinner, one message — and the product's whole set back,
  /// which is what every stock-photo write answers with.
  Future<void> _runStockPhotoWrite(
    Future<List<StockPhoto>> Function(StockPhotoRepository repo) write, {
    required String message,
  }) async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _stockPhotoBusy = true);

    try {
      final photos = await write(ref.read(stockPhotoRepositoryProvider));

      if (!mounted) return;

      setState(() => _stockPhotos = photos);

      // The list's thumbnail falls back to the first stock photo.
      if (widget.existing?.id case final id?) {
        ref.read(stockCoverLoaderProvider).forget(id);
      }

      messenger.showSnackBar(SnackBar(content: Text(message)));
    } on ApiException catch (e) {
      // Over the cap the server answers 400 with a message worth showing.
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.somethingWentWrong)));
    } finally {
      if (mounted) setState(() => _stockPhotoBusy = false);
    }
  }

  Future<void> _viewPhoto(ProductImage image) => showPhotoViewer(
    context,
    [for (final i in _images) i.imagePath],
    initialIndex: _images.indexOf(image),
  );

  /// Tap on an uploaded photo: look at it, make it the cover, or delete it.
  Future<void> _photoOptions(ProductImage image) async {
    final l = context.l;
    final c = context.c;

    final action = await showKomeroSheet<String>(
      context,
      title: l.photos,
      builder: (sheetContext) => Column(
        children: [
          ListTile(
            leading: const Icon(LucideIcons.zoom_in),
            title: Text(l.viewPhoto),
            onTap: () => Navigator.of(sheetContext).pop('view'),
          ),
          if (!image.isCover)
            ListTile(
              leading: const Icon(LucideIcons.star),
              title: Text(l.setAsCover),
              onTap: () => Navigator.of(sheetContext).pop('cover'),
            ),
          ListTile(
            leading: Icon(LucideIcons.trash, color: c.error),
            title: Text(l.delete, style: TextStyle(color: c.error)),
            onTap: () => Navigator.of(sheetContext).pop('delete'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (action == 'view') await _viewPhoto(image);
    if (action == 'cover') await _setCover(image);
    if (action == 'delete') await _deleteImage(image);
  }

  /// Straight to the server, like delete: the cover is its own endpoint.
  Future<void> _setCover(ProductImage image) async {
    final l = context.l;
    final productId = widget.existing?.id;

    if (productId == null || _deletingImage) return;

    final messenger = ScaffoldMessenger.of(context);

    setState(() => _deletingImage = true);

    try {
      final now = await ref
          .read(productRepositoryProvider)
          .makeCover(productId, image);

      if (!mounted) return;

      final coverIds = {
        for (final i in now)
          if (i.isCover) i.id,
      };

      // Keep the strip's own (maybe not yet saved) order; only the flags
      // come from the server.
      setState(() {
        _images = [
          for (final i in _images)
            ProductImage(
              id: i.id,
              productId: i.productId,
              imagePath: i.imagePath,
              isCover: coverIds.contains(i.id),
              displayOrder: i.displayOrder,
            ),
        ];
      });

      ref.invalidate(productListProvider);
      ref.invalidate(_productProvider(productId));

      messenger.showSnackBar(SnackBar(content: Text(l.coverSet)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.somethingWentWrong)));
    } finally {
      if (mounted) setState(() => _deletingImage = false);
    }
  }

  /// From the photo menu: confirm, then delete it from the
  /// product straight away (not on Save — it is already on the server).
  Future<void> _deleteImage(ProductImage image) async {
    final l = context.l;
    final productId = widget.existing?.id;

    if (productId == null || _deletingImage) return;

    final confirmed = await confirmSheet(
      context,
      title: l.deletePhotoConfirm,
      confirmLabel: l.delete,
      destructive: true,
    );

    if (!confirmed || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);

    setState(() => _deletingImage = true);

    try {
      final left = await ref
          .read(productRepositoryProvider)
          .deleteImage(productId, image);

      if (!mounted) return;

      setState(() {
        _deletedImageIds.add(image.id);
        _images = left;
      });

      ref.invalidate(productListProvider);
      ref.invalidate(_productProvider(productId));

      messenger.showSnackBar(SnackBar(content: Text(l.photoDeleted)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.somethingWentWrong)));
    } finally {
      if (mounted) setState(() => _deletingImage = false);
    }
  }

  /// Camera or library — asked once, here, instead of standing as two
  /// permanent tiles in the photo strip.
  Future<void> _choosePhotoSource() async {
    final l = context.l;

    final fromCamera = await showKomeroSheet<bool>(
      context,
      title: l.addPhoto,
      builder: (sheetContext) => Column(
        children: [
          ListTile(
            leading: const Icon(LucideIcons.camera),
            title: Text(l.takePhoto),
            onTap: () => Navigator.of(sheetContext).pop(true),
          ),
          ListTile(
            leading: const Icon(LucideIcons.images),
            title: Text(l.chooseFromLibrary),
            onTap: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );

    if (fromCamera == null || !mounted) return;

    await _pickPhotos(fromCamera: fromCamera);
  }

  /// A long field gets the whole screen. The controller stays the state, so
  /// the save path is untouched by where the text was typed.
  Future<void> _editText({
    required String title,
    required TextEditingController controller,
  }) async {
    final text = await editText(
      context,
      title: title,
      subtitle: _editorSubtitle,
      initial: controller.text,
      // Both description fields are stored as markup and rendered as markup on
      // the storefront, so the editor offers the marks for it.
      formatting: true,
    );

    if (text == null || !mounted) return;

    setState(() => controller.text = text);
  }

  /// The translatable fields as they stand right now, whichever language
  /// the form is currently showing.
  Map<String, String> _shownFields() => {
    'Name': _name.text,
    'ShortDescription': _shortDescription.text,
    'Description': _descriptionHtml ?? '',
    'MetaTitle': _metaTitle.text,
    'MetaDescription': _metaDescription.text,
  };

  void _showFields(Map<String, String> values) {
    _name.text = values['Name'] ?? '';
    _shortDescription.text = values['ShortDescription'] ?? '';
    _descriptionHtml = values['Description'];
    _metaTitle.text = values['MetaTitle'] ?? '';
    _metaDescription.text = values['MetaDescription'] ?? '';
  }

  /// Puts what is on screen back where it came from, so switching languages
  /// — or saving from one — never drops what was typed.
  void _stashShown() {
    if (_locale == null) {
      _parked = _shownFields();
    } else {
      writeTranslation(_translations, _locale!, _shownFields());
    }
  }

  void _switchLocale(String? next) {
    if (next == _locale) return;

    _stashShown();

    setState(() {
      _locale = next;
      _showFields(
        next == null
            ? (_parked ?? const {})
            : {
                for (final key in productTranslatableFields)
                  key: translationOf(_translations, next, key),
              },
      );
    });
  }

  /// What a full-screen editor shows under its title: the product, and the
  /// language being edited when it is not the store's own — the editor is
  /// the same one in every language, so it has to say which it is in.
  String? get _editorSubtitle {
    final name = _name.text.trim();
    final tag = _locale?.toUpperCase();

    if (tag == null) return name.isEmpty ? null : name;

    return name.isEmpty ? tag : '$name · $tag';
  }

  String get _descriptionPreview => htmlToPlainText(_descriptionHtml);

  /// The long description gets the editor with pictures and video in it, which
  /// is the one the web admin offers for the same field.
  Future<void> _editDescription() async {
    final html = await editRichText(
      context,
      title: context.l.description,
      subtitle: _editorSubtitle,
      initialHtml: _descriptionHtml ?? '',
    );

    if (html == null || !mounted) return;

    setState(() => _descriptionHtml = html);
  }

  Future<void> _pick({
    required String title,
    required List<NamedRef> items,
    required String? selected,
    required ValueChanged<String?> onPicked,
  }) async {
    final chosen = await pickOne<NamedRef>(
      context,
      title: title,
      items: items,
      labelOf: (item) => item.name,
      selected: _refOf(items, selected),
      // Categories nest; brands come back flat, so this is a no-op for them.
      idOf: (item) => item.id,
      parentOf: (item) => item.parentId,
    );

    // null is "backed out"; a result carrying a null value is "cleared it".
    if (chosen == null || !mounted) return;

    onPicked(chosen.value?.id);
  }

  static NamedRef? _refOf(List<NamedRef> items, String? id) {
    for (final item in items) {
      if (item.id == id) return item;
    }

    return null;
  }

  static String? _nameOf(List<NamedRef> items, String? id) =>
      _refOf(items, id)?.name;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final translating = _locale != null;
    // Without these the form is a read-only look at the product.
    final maySave = ref.allowed(
      _isNew ? Perm.productsCreate : Perm.productsEdit,
    );
    final mayPhotos = ref.allowed(Perm.productsPhotos);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final brands = ref.watch(brandsProvider).value ?? const [];
    final existingImages = _images;
    final stockPhotos = _stockPhotos ?? const <StockPhoto>[];

    final existingName = widget.existing?.name.trim() ?? '';
    final domain = ref.watch(sessionProvider).domain;
    final slug = widget.existing?.slug?.trim();
    final handle = (slug != null && slug.isNotEmpty)
        ? slug
        : widget.existing?.id;
    final previewUrl = (_isNew || domain == null || handle == null)
        ? ''
        : 'https://$domain/product/${Uri.encodeComponent(handle)}';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isNew
              ? l.addProduct
              : (existingName.isEmpty ? l.editProduct : existingName),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      bottomNavigationBar: maySave
          ? BottomAction(
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.primaryForeground,
                        ),
                      )
                    : Text(l.save),
              ),
            )
          : null,
      // Over-pull the form to see the product live on the storefront.
      body: PullToPreview(
        url: previewUrl,
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              // Translation happens in the fields themselves: pick a language
              // and the form below is that language.
              LanguageBar(locale: _locale, onChanged: _switchLocale),
              SectionTitle(
                l.photos,
                isFirst: true,
                trailing: existingImages.isEmpty
                    ? null
                    : Text(
                        l.photoStripHint,
                        style: TextStyle(fontSize: 12, color: c.textMuted),
                      ),
              ),
              SizedBox(
                height: 104,
                // Uploaded photos drag (hold, then move) into order; the
                // photos waiting for Save and the add tile follow them.
                child: ReorderableListView.builder(
                  scrollDirection: Axis.horizontal,
                  buildDefaultDragHandles: !(_busy || translating),
                  itemCount: existingImages.length,
                  onReorderStart: (_) => HapticFeedback.mediumImpact(),
                  onReorder: (from, to) {
                    setState(() {
                      // `to` is the slot as it stood BEFORE the drag was lifted
                      // out, so dragging right lands one place too far without
                      // this — the documented contract of onReorder.
                      if (to > from) to -= 1;

                      final moved = _images.removeAt(from);

                      _images.insert(to, moved);
                      _orderChanged = true;
                    });
                  },
                  proxyDecorator: (child, _, _) =>
                      Material(color: Colors.transparent, child: child),
                  itemBuilder: (context, n) {
                    final image = existingImages[n];

                    return Padding(
                      key: ValueKey('img-${image.id}'),
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        // Without the photo permission a tap still zooms.
                        onTap: _busy || translating
                            ? null
                            : () {
                                HapticFeedback.lightImpact();
                                mayPhotos
                                    ? _photoOptions(image)
                                    : _viewPhoto(image);
                              },
                        child: Stack(
                          children: [
                            EntityThumb(path: image.imagePath, size: 104),
                            if (image.isCover)
                              Positioned(
                                left: 4,
                                bottom: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.primary,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    l.coverPhoto,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: c.primaryForeground,
                                    ),
                                  ),
                                ),
                              ),
                            if (_deletingImage)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black26,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                  footer: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < _newPhotos.length; i++) ...[
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(_newPhotos[i].path),
                                width: 104,
                                height: 104,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  setState(() => _newPhotos.removeAt(i));
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: c.overlay.withValues(alpha: 0.7),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    LucideIcons.x,
                                    size: 14,
                                    color: c.onOverlay,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                      ],
                      // The add tile sits after the photos, not before them:
                      // it is the end of the strip you reach by scrolling
                      // past what is already there.
                      _AddPhotoTile(
                        onTap: _busy || translating || !mayPhotos || !maySave
                            ? null
                            : _choosePhotoSource,
                      ),
                    ],
                  ),
                ),
              ),
              // How the product looks in the warehouse or on the shelf, for
              // staff only: the shop never shows these. A new product has no
              // id to hang them off yet, so the section appears once it is
              // saved.
              if (!_isNew) ...[
                const SizedBox(height: 18),
                SectionTitle(
                  l.stockPhotos,
                  trailing: Text(
                    l.stockPhotosStaffOnly,
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ),
                SizedBox(
                  height: 104,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: stockPhotos.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, n) {
                      if (n == stockPhotos.length) {
                        return _AddPhotoTile(
                          onTap:
                              _busy ||
                                  translating ||
                                  !mayPhotos ||
                                  _stockPhotoBusy ||
                                  stockPhotos.length >=
                                      StockPhoto.maxPerProduct
                              ? null
                              : _addStockPhoto,
                        );
                      }

                      final photo = stockPhotos[n];

                      return GestureDetector(
                        onTap: _stockPhotoBusy || !mayPhotos
                            ? null
                            : () {
                                HapticFeedback.lightImpact();
                                _stockPhotoOptions(photo);
                              },
                        child: Stack(
                          children: [
                            EntityThumb(path: photo.url, size: 104),
                            // The first one stands in for a product with no
                            // web image, here and in the POS.
                            if (n == 0)
                              Positioned(
                                left: 4,
                                bottom: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.overlay.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    l.showFirst,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: c.onOverlay,
                                    ),
                                  ),
                                ),
                              ),
                            if (_stockPhotoBusy)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black26,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (stockPhotos.length >= StockPhoto.maxPerProduct)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l.stockPhotoLimit(StockPhoto.maxPerProduct),
                      style: TextStyle(fontSize: 12, color: c.textMuted),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              // A real field, not a bare heading: it never read as something
              // you could type in, and a long name was cut off at one line
              // instead of wrapping.
              TextFormField(
                controller: _name,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                  color: c.text,
                ),
                decoration: InputDecoration(
                  labelText: l.productName,
                  // While translating, what a shopper sees in this language
                  // until the field is filled in.
                  hintText: translating ? (_parked?['Name']) : null,
                  hintMaxLines: 2,
                ),
                // Only the store language's name is required: an empty
                // translation is a field that falls back, not a mistake.
                validator: (v) =>
                    !translating && (v == null || v.trim().isEmpty)
                    ? l.requiredField
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _price,
                      // A price is the same number in every language, so it is
                      // shown but not editable while translating.
                      enabled: !translating,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(labelText: l.price),
                      validator: (v) =>
                          !translating && num.tryParse(v?.trim() ?? '') == null
                          ? l.invalidPrice
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _salePrice,
                      enabled: !translating,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(labelText: l.salePrice),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _sku,
                enabled: !translating,
                decoration: InputDecoration(labelText: l.sku),
              ),
              if (_isNew) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _initialStock,
                  enabled: !translating,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l.initialStock),
                ),
              ],
              const SizedBox(height: 24),
              SectionTitle(l.category),
              Column(
                children: [
                  EditorRow(
                    icon: LucideIcons.layout_grid,
                    label: _categoryId == null
                        ? l.selectValue(l.category)
                        : l.category,
                    value: _nameOf(categories, _categoryId),
                    onTap: translating
                        ? null
                        : () => _pick(
                            title: l.category,
                            items: categories,
                            selected: _categoryId,
                            onPicked: (id) =>
                                setState(() => _categoryId = id),
                          ),
                  ),
                  const _RowDivider(),
                  EditorRow(
                    icon: LucideIcons.tag,
                    label: _brandId == null
                        ? l.selectValue(l.brand)
                        : l.brand,
                    value: _nameOf(brands, _brandId),
                    onTap: translating
                        ? null
                        : () => _pick(
                            title: l.brand,
                            items: brands,
                            selected: _brandId,
                            onPicked: (id) => setState(() => _brandId = id),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SelectField<ProductCondition>(
                label: l.condition,
                value: _condition,
                options: [
                  SelectOption(
                    value: ProductCondition.isNew,
                    label: l.conditionNew,
                  ),
                  SelectOption(
                    value: ProductCondition.used,
                    label: l.conditionUsed,
                  ),
                  SelectOption(
                    value: ProductCondition.likeNew,
                    label: l.conditionLikeNew,
                  ),
                ],
                onChanged: translating
                    ? null
                    : (v) => setState(() => _condition = v),
              ),
              const SizedBox(height: 24),
              SectionTitle(l.description),
              Column(
                children: [
                  EditorRow(
                    label: _shortDescription.text.trim().isEmpty
                        ? l.addValue(l.shortDescription)
                        : l.shortDescription,
                    value: _shortDescription.text,
                    onTap: () => _editText(
                      title: l.shortDescription,
                      controller: _shortDescription,
                    ),
                  ),
                  const _RowDivider(),
                  EditorRow(
                    label: _descriptionPreview.isEmpty
                        ? l.addValue(l.description)
                        : l.description,
                    // The row shows the words, never the tags.
                    value: _descriptionPreview,
                    onTap: _editDescription,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SectionTitle(l.visibility),
              Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isActive,
                    onChanged: ticked(translating
                        ? null
                        : (v) => setState(() => _isActive = v)),
                    title: Text(
                      l.publishedOnline,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isNewArrival,
                    onChanged: ticked(translating
                        ? null
                        : (v) => setState(() => _isNewArrival = v)),
                    title: Text(
                      l.markNewArrival,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isLiquidated,
                    onChanged: ticked(translating
                        ? null
                        : (v) => setState(() => _isLiquidated = v)),
                    title: Text(
                      l.markLiquidated,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isComingSoon,
                    onChanged: ticked(translating
                        ? null
                        : (v) => setState(() => _isComingSoon = v)),
                    title: Text(
                      l.markComingSoon,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  // Pre-order. It changes what a shopper can do rather than
                  // how the product is labelled, so it carries the sentence
                  // that says what happens — the same wording the web admin
                  // puts under its checkbox.
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _continueSelling,
                    onChanged: ticked(translating
                        ? null
                        : (v) => setState(() => _continueSelling = v)),
                    title: Text(
                      l.continueSelling,
                      style: const TextStyle(fontSize: 16),
                    ),
                    subtitle: Text(
                      l.continueSellingHint,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: c.textMuted,
                      ),
                    ),
                    isThreeLine: true,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (_status != null) ...[
                Text(
                  _status!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: c.textMuted),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 24),
              SectionTitle(l.seo),
              Text(
                l.seoHint,
                style: TextStyle(fontSize: 13, color: c.textSecondary),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _slug,
                enabled: !translating,
                decoration: InputDecoration(labelText: l.urlHandle),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _metaTitle,
                decoration: InputDecoration(
                  labelText: l.metaTitle,
                  hintText: translating ? (_parked?['MetaTitle']) : null,
                  hintMaxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _metaDescription,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l.metaDescription,
                  hintText: translating ? (_parked?['MetaDescription']) : null,
                  hintMaxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _metaKeywords,
                enabled: !translating,
                decoration: InputDecoration(labelText: l.metaKeywords),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _canonical,
                enabled: !translating,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: l.canonicalUrl),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _gtin,
                enabled: !translating,
                decoration: InputDecoration(labelText: l.gtin),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _mpn,
                enabled: !translating,
                decoration: InputDecoration(labelText: l.mpn),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isIndexable,
                onChanged: ticked(translating
                    ? null
                    : (v) => setState(() => _isIndexable = v)),
                title: Text(
                  l.allowIndexing,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The tile at the end of the photo strip.
class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 104,
        height: 104,
        decoration: BoxDecoration(
          color: c.surfaceHover,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(LucideIcons.plus, size: 26, color: c.textSecondary),
      ),
    );
  }
}

/// Hairline between two [EditorRow]s inside one panel.
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(height: 1, indent: 32, color: context.c.border);
  }
}
