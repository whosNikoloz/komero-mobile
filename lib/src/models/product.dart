enum StockStatus {
  inStock(0),
  outOfStock(1);

  const StockStatus(this.wire);

  final int wire;

  static StockStatus fromWire(Object? v) {
    final i = v is int ? v : int.tryParse('$v');

    return i == 1 ? StockStatus.outOfStock : StockStatus.inStock;
  }
}

enum ProductCondition {
  isNew(0),
  used(1),
  likeNew(2);

  const ProductCondition(this.wire);

  final int wire;

  static ProductCondition fromWire(Object? v) {
    final i = v is int ? v : int.tryParse('$v');

    return ProductCondition.values.firstWhere(
      (c) => c.wire == i,
      orElse: () => ProductCondition.isNew,
    );
  }
}

/// Product images are `{ imagePath, isCover, ... }` objects — never bare
/// strings, whatever the web `ProductResponseModel` type suggests.
class ProductImage {
  ProductImage({
    required this.id,
    required this.productId,
    required this.imagePath,
    required this.isCover,
    required this.displayOrder,
  });

  final String id;
  final String productId;
  final String imagePath;
  final bool isCover;
  final int displayOrder;

  factory ProductImage.fromJson(Map<String, dynamic> j) => ProductImage(
        id: '${j['id']}',
        productId: '${j['productId']}',
        imagePath: '${j['imagePath'] ?? ''}',
        isCover: j['isCover'] == true,
        displayOrder: (j['displayOrder'] ?? 0) is int
            ? j['displayOrder'] as int
            : int.tryParse('${j['displayOrder']}') ?? 0,
      );
}

/// A staff-only picture of the product as it sits in the warehouse or on the
/// shelf, so an operator can recognise the box at a glance.
///
/// Deliberately separate from [ProductImage]: stock photos never reach the web
/// shop, and the public product endpoints do not return them. Only the admin
/// routes do — `product-stock-photos/*`, the barcode lookup and the POS
/// catalog.
class StockPhoto {
  StockPhoto({
    required this.id,
    required this.url,
    required this.displayOrder,
  });

  /// What the server accepts per product; the strip stops offering "add" here.
  static const maxPerProduct = 10;

  final String id;
  final String url;
  final int displayOrder;

  factory StockPhoto.fromJson(Map<String, dynamic> j) => StockPhoto(
        id: '${j['id']}',
        url: '${j['url'] ?? ''}',
        displayOrder: j['displayOrder'] is int
            ? j['displayOrder'] as int
            : int.tryParse('${j['displayOrder']}') ?? 0,
      );
}

class NamedRef {
  NamedRef({
    required this.id,
    required this.name,
    this.parentId,
    this.translations = const {},
    this.image,
  });

  final String id;
  final String name;

  /// The first of its photos, when it has any.
  final String? image;

  /// Categories and brands both carry one; it is what the picker and the
  /// catalog list build their tree from.
  final String? parentId;

  /// `{locale: {Field: text}}`, as the API stores a record's other
  /// languages. Kept here so the catalog editor can hand it back unchanged
  /// when nobody touched it.
  final Map<String, Map<String, String>> translations;

  factory NamedRef.fromJson(Map? j) => NamedRef(
        id: '${j?['id'] ?? ''}',
        name: '${j?['name'] ?? ''}',
        parentId: (j?['parentId'] as String?)?.isEmpty == true
            ? null
            : j?['parentId'] as String?,
        translations: _translations(j?['translations']),
        image: switch (j?['images']) {
          [final String path, ...] => path,
          [{'imagePath': final String path}, ...] => path,
          // A category may carry only its share picture.
          _ => j?['ogImage'] as String?,
        },
      );

  static Map<String, Map<String, String>> _translations(Object? raw) {
    if (raw is! Map) return const {};

    return {
      for (final entry in raw.entries)
        if (entry.value is Map)
          '${entry.key}': {
            for (final f in (entry.value as Map).entries)
              if (f.value != null) '${f.key}': '${f.value}',
          },
    };
  }
}

/// Depth-first order with each item's depth, so children read as indented
/// rows under their parent. Items whose parent is missing count as roots,
/// which also keeps a broken link from hiding them.
///
/// The tree reads open: a node's children are listed unless its id is in
/// [collapsed]. `hasChildren` is what a row hangs its twisty off.
List<({T item, int depth, bool hasChildren})> orderAsTree<T>(
  List<T> items, {
  required String? Function(T) idOf,
  required String? Function(T) parentOf,
  Set<String> collapsed = const {},
}) {
  final ids = {for (final item in items) idOf(item)};
  final byParent = <String?, List<T>>{};

  for (final item in items) {
    final parent = parentOf(item);
    byParent.putIfAbsent(ids.contains(parent) ? parent : null, () => []).add(item);
  }

  final out = <({T item, int depth, bool hasChildren})>[];

  void walk(String? parent, int depth) {
    for (final item in byParent[parent] ?? const []) {
      final id = idOf(item);
      final hasChildren = byParent[id]?.isNotEmpty ?? false;

      out.add((item: item, depth: depth, hasChildren: hasChildren));

      if (depth < 6 && hasChildren && !collapsed.contains(id)) {
        walk(id, depth + 1);
      }
    }
  }

  walk(null, 0);

  return out;
}

class Product {
  Product({
    required this.id,
    required this.name,
    required this.price,
    required this.status,
    required this.condition,
    this.sku,
    this.slug,
    this.discountPrice,
    this.description,
    this.shortDescription,
    this.images = const [],
    this.brand,
    this.category,
    this.isActive = true,
    this.isNewArrival = false,
    this.isLiquidated = false,
    this.isComingSoon = false,
    this.stockQuantity,
    this.metaTitle,
    this.metaDescription,
    this.metaKeywords,
    this.gtin,
    this.mpn,
    this.isIndexable = true,
    this.canonicalOverride,
    this.continueSellingWhenOutOfStock = false,
    this.raw = const {},
  });

  final String id;
  final String name;
  final num price;
  final StockStatus status;
  final ProductCondition condition;
  final String? sku;
  final String? slug;
  final num? discountPrice;
  final String? description;
  final String? shortDescription;
  final List<ProductImage> images;
  final NamedRef? brand;
  final NamedRef? category;
  final bool isActive;
  final bool isNewArrival;
  final bool isLiquidated;
  final bool isComingSoon;
  final int? stockQuantity;
  final String? metaTitle;
  final String? metaDescription;
  final String? metaKeywords;
  final String? gtin;
  final String? mpn;
  final bool isIndexable;
  final String? canonicalOverride;

  /// Shopify's "continue selling when out of stock", as the web admin calls
  /// it: at zero stock the product stays buyable as a pre-order, the order
  /// line is marked IsPreOrder and stock is allowed below zero to record how
  /// many units the store owes. Mirrors `commerce/lib/preorder.ts`.
  final bool continueSellingWhenOutOfStock;

  /// The record exactly as the API sent it.
  ///
  /// `Product/update-product` replaces the row rather than patching it, so an
  /// edit has to send back everything — including the fields this app has no
  /// editor for (facet values, subscription settings, rail sections, group
  /// membership, translations). Keeping the source map is what lets
  /// [toRequestJson] put them back untouched, the way the web admin's
  /// `{...current, ...changes}` does.
  final Map<String, dynamic> raw;

  String? get coverImage {
    if (images.isEmpty) return null;

    for (final i in images) {
      if (i.isCover) return i.imagePath;
    }

    return images.first.imagePath;
  }

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        price: (j['price'] ?? 0) as num,
        status: StockStatus.fromWire(j['status']),
        condition: ProductCondition.fromWire(j['condition']),
        sku: j['sku'] as String?,
        slug: j['slug'] as String?,
        discountPrice: j['discountPrice'] as num?,
        description: j['description'] as String?,
        shortDescription: j['shortDescription'] as String?,
        images: ((j['images'] ?? const []) as List)
            .whereType<Map>()
            .map((e) => ProductImage.fromJson(e.cast<String, dynamic>()))
            .toList(),
        brand: j['brand'] == null ? null : NamedRef.fromJson(j['brand'] as Map),
        category:
            j['category'] == null ? null : NamedRef.fromJson(j['category'] as Map),
        isActive: j['isActive'] != false,
        isNewArrival: j['isNewArrival'] == true,
        isLiquidated: j['isLiquidated'] == true,
        isComingSoon: j['isComingSoon'] == true,
        stockQuantity: j['stockQuantity'] as int?,
        metaTitle: j['metaTitle'] as String?,
        metaDescription: j['metaDescription'] as String?,
        metaKeywords: j['metaKeywords'] as String?,
        gtin: j['gtin'] as String?,
        mpn: j['mpn'] as String?,
        isIndexable: j['isIndexable'] != false,
        canonicalOverride: j['canonicalOverride'] as String?,
        continueSellingWhenOutOfStock:
            j['continueSellingWhenOutOfStock'] == true,
        raw: j,
      );

  /// Facet links in the write shape, carried over from the record as it was
  /// read. The phone has no facet editor, so the only correct thing to send is
  /// what the product already had — and the request model wants
  /// `{id, facetValueId}` where the response carries a richer row.
  ///
  /// A product inside a variant group also lists its siblings' values, with
  /// only its own marked `isSelected`; sending the lot would hand one variant
  /// every colour in the group. Same rule as the web admin's edit modal.
  List<Map<String, String>> get _facetValues {
    final source = (raw['productFacetValues'] ?? const []) as List;
    final grouped = raw['productGroupId'] != null;

    return [
      for (final value in source.whereType<Map>())
        if (!grouped || value['isSelected'] == true)
          {
            'id': '${value['id'] ?? value['facetValueId'] ?? ''}',
            'facetValueId': '${value['facetValueId'] ?? ''}',
          },
    ];
  }

  /// The write shape: `brandId`/`categoryId` instead of nested objects, and
  /// `productFacetValues` is required by the backend even when empty.
  ///
  /// Built on top of [raw] rather than from scratch: the endpoint replaces the
  /// record, so anything left out here is wiped from the storefront. Before
  /// this merge, saving a price on the phone cleared the product's facets,
  /// its Subscribe & Save settings and its rail sections.
  Map<String, dynamic> toRequestJson({
    required String brandId,
    required String categoryId,
    int? initialStock,
  }) =>
      {
        ...raw,
        'id': id,
        'name': name,
        if (sku != null) 'sku': sku,
        if (slug != null) 'slug': slug,
        'price': price,
        if (discountPrice != null) 'discountPrice': discountPrice,
        'status': status.wire,
        'condition': condition.wire,
        if (description != null) 'description': description,
        if (shortDescription != null) 'shortDescription': shortDescription,
        'brandId': brandId,
        'categoryId': categoryId,
        'isActive': isActive,
        'isNewArrival': isNewArrival,
        'isLiquidated': isLiquidated,
        'isComingSoon': isComingSoon,
        'continueSellingWhenOutOfStock': continueSellingWhenOutOfStock,
        'productFacetValues': _facetValues,
        'initialStock': ?initialStock,
        'stockQuantity': ?stockQuantity,
        // Sent even when empty: the update endpoint replaces the record, so a
        // field left out here is a field wiped on the storefront.
        'metaTitle': metaTitle ?? '',
        'metaDescription': metaDescription ?? '',
        'metaKeywords': metaKeywords ?? '',
        'gtin': gtin ?? '',
        'mpn': mpn ?? '',
        'isIndexable': isIndexable,
        'canonicalOverride': canonicalOverride ?? '',
        // Response-only nesting the request model has no room for; brandId
        // and categoryId above carry the same information.
      }..removeWhere((key, _) => key == 'brand' || key == 'category');
}

/// How the product list is sorted. Maps to the `sortColumn`/`sortOrder` pair
/// the catalog endpoints take (see `mapSort` in commerce/productService.ts).
enum ProductSort {
  nameAsc('name', 'asc'),
  priceLow('price', 'asc'),
  priceHigh('price', 'desc'),
  newest('date', 'desc');

  const ProductSort(this.column, this.order);

  final String column;
  final String order;
}

/// How far [sale] is below [price], in whole percent; 0 when it is not a sale.
/// Rounded, so 20% off 9.99 is 20 and not 19.9: the filter and the label on the
/// row have to agree.
int discountPercent(num price, num? sale) =>
    sale == null || sale <= 0 || sale >= price
    ? 0
    : ((price - sale) / price * 100).round();

/// How much off, in percent, both ends included. Either end may be open, but a
/// product at full price is never in it: "up to 20%" is about sales.
class DiscountRange {
  const DiscountRange._(this.min, this.max);

  /// Null for a range open at both ends, which asks nothing.
  static DiscountRange? of(int? min, int? max) =>
      min == null && max == null ? null : DiscountRange._(min, max);

  final int? min;
  final int? max;

  bool holds(int percent) =>
      percent >= (min ?? 1) && percent > 0 && percent <= (max ?? 100);

  @override
  String toString() => max == null
      ? '>= $min%'
      : min == null
      ? '<= $max%'
      : '$min% - $max%';
}

/// Body of `POST Product/get-products-by-filtering` — the backend's FilterModel.
class ProductFilter {
  const ProductFilter({
    this.categoryIds = const [],
    this.brandIds = const [],
    this.stockStatus,
    this.isNewArrival,
    this.isDiscounted,
    this.isLiquidated,
    this.minPrice,
    this.maxPrice,
    this.discount,
    this.sort = ProductSort.nameAsc,
  });

  final List<String> categoryIds;
  final List<String> brandIds;
  final StockStatus? stockStatus;
  final bool? isNewArrival;
  final bool? isDiscounted;
  final bool? isLiquidated;
  final num? minPrice;
  final num? maxPrice;

  /// How far off the price. The endpoint only knows "discounted", so
  /// [ProductRepository.browse] works the percent out itself.
  final DiscountRange? discount;
  final ProductSort sort;

  /// Sort alone is not a filter — it changes order, not membership, so it must
  /// not push the screen onto the filtering endpoint.
  bool get isEmpty =>
      categoryIds.isEmpty &&
      brandIds.isEmpty &&
      stockStatus == null &&
      isNewArrival == null &&
      isDiscounted == null &&
      isLiquidated == null &&
      minPrice == null &&
      maxPrice == null &&
      discount == null;

  /// What the "N filters" badge counts.
  int get activeCount => [
        categoryIds.isNotEmpty,
        brandIds.isNotEmpty,
        stockStatus != null,
        isNewArrival != null,
        isDiscounted != null,
        isLiquidated != null,
        minPrice != null || maxPrice != null,
        discount != null,
      ].where((on) => on).length;

  ProductFilter copyWith({
    List<String>? categoryIds,
    List<String>? brandIds,
    StockStatus? stockStatus,
    bool? isNewArrival,
    bool? isDiscounted,
    bool? isLiquidated,
    num? minPrice,
    num? maxPrice,
    DiscountRange? discount,
    ProductSort? sort,
    bool clearStockStatus = false,
    bool clearFlags = false,
    bool clearPrice = false,
    // The three flags are independent — turning "discounted" off must not
    // take "new arrival" with it, which is what the blanket clearFlags did
    // when it was the only way to unset one.
    bool clearNewArrival = false,
    bool clearDiscounted = false,
    bool clearLiquidated = false,
    bool clearMinPrice = false,
    bool clearMaxPrice = false,
    bool clearDiscount = false,
  }) =>
      ProductFilter(
        categoryIds: categoryIds ?? this.categoryIds,
        brandIds: brandIds ?? this.brandIds,
        stockStatus: clearStockStatus ? null : (stockStatus ?? this.stockStatus),
        isNewArrival: clearFlags || clearNewArrival
            ? null
            : (isNewArrival ?? this.isNewArrival),
        isDiscounted: clearFlags || clearDiscounted
            ? null
            : (isDiscounted ?? this.isDiscounted),
        isLiquidated: clearFlags || clearLiquidated
            ? null
            : (isLiquidated ?? this.isLiquidated),
        minPrice: clearPrice || clearMinPrice ? null : (minPrice ?? this.minPrice),
        maxPrice: clearPrice || clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
        discount: clearDiscount ? null : (discount ?? this.discount),
        sort: sort ?? this.sort,
      );

  Map<String, dynamic> toJson() => {
        if (categoryIds.isNotEmpty) 'categoryIds': categoryIds,
        if (brandIds.isNotEmpty) 'brandIds': brandIds,
        if (stockStatus != null) 'stockStatus': stockStatus!.wire,
        if (isNewArrival != null) 'isNewArrival': isNewArrival,
        if (discount != null || isDiscounted != null)
          'isDiscounted': discount != null || isDiscounted!,
        if (isLiquidated != null) 'isLiquidated': isLiquidated,
        if (minPrice != null) 'minPrice': minPrice,
        if (maxPrice != null) 'maxPrice': maxPrice,
      };
}

// ─────────────────────────────────────────────────── bulk product changes

/// How a bulk price change reads the number it is given — the same three
/// modes the web admin's selection bar offers.
enum BulkPriceMode {
  /// `-10` lowers every price by 10%.
  percent,

  /// `-5` takes 5 off every price.
  amount,

  /// Every selected product ends on this exact price.
  set;

  String get wire => name;
}

/// One change for a whole selection. Exactly one of visibility, category or
/// price per request: `Product/bulk-update` rejects a body carrying two.
class BulkProductChange {
  const BulkProductChange._(this._json);

  /// What the server takes in one call, and what the bar refuses to send
  /// past. Mirrors the web admin's MAX_BULK.
  static const maxProducts = 500;

  factory BulkProductChange.visibility(bool isActive) =>
      BulkProductChange._({'isActive': isActive});

  factory BulkProductChange.category(String categoryId) =>
      BulkProductChange._({'categoryId': categoryId});

  factory BulkProductChange.price(BulkPriceMode mode, num value) =>
      BulkProductChange._({
        'price': {'mode': mode.wire, 'value': value},
      });

  final Map<String, dynamic> _json;

  Map<String, dynamic> toJson() => _json;
}
