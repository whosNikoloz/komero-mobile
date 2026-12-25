/// `GET Stock/get-all-stocks` and friends.
class ProductStock {
  ProductStock({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.reservedQuantity,
    required this.availableQuantity,
    this.lastUpdated,
    this.locationId,
    this.locationName,
  });

  final String id;
  final String productId;
  final String productName;
  final int quantity;
  final int reservedQuantity;
  final int availableQuantity;
  final DateTime? lastUpdated;

  /// Absent on pre-locations responses.
  final String? locationId;
  final String? locationName;

  factory ProductStock.fromJson(Map<String, dynamic> j) => ProductStock(
        id: '${j['id']}',
        productId: '${j['productId']}',
        productName: '${j['productName'] ?? ''}',
        quantity: _int(j['quantity']),
        reservedQuantity: _int(j['reservedQuantity']),
        availableQuantity: _int(j['availableQuantity']),
        lastUpdated: DateTime.tryParse('${j['lastUpdated']}'),
        locationId: j['locationId'] as String?,
        locationName: _branch(j['locationName']),
      );
}

enum StockLocationKind {
  warehouse(1),
  store(2);

  const StockLocationKind(this.wire);

  final int wire;

  static StockLocationKind fromWire(Object? v) {
    final i = v is int ? v : int.tryParse('$v');

    return i == 2 ? StockLocationKind.store : StockLocationKind.warehouse;
  }
}

/// Seeded in every tenant DB; holds all stock that predates locations.
const kMainWarehouseId = '5d0c2a1e-0000-4000-8000-000000000001';

/// A branch name without the ERP code shops prefix it with
/// ("1610000100 - გლდანი"), which eats the whole width of a tight label.
String branchName(String name) =>
    name.replaceFirst(RegExp(r'^\s*\d+\s*[-–—]\s*(?=\S)'), '');

/// Every branch name is read through this, so no screen shows the code.
String? _branch(Object? name) => name is String ? branchName(name) : null;

class StockLocation {
  StockLocation({
    required this.id,
    required this.name,
    required this.kind,
    required this.isWebSource,
    required this.isActive,
    required this.productCount,
    required this.totalQuantity,
    required this.totalReserved,
  });

  final String id;
  final String name;
  final StockLocationKind kind;

  /// The one location the web shop shows, reserves and sells from.
  final bool isWebSource;
  final bool isActive;
  final int productCount;
  final int totalQuantity;
  final int totalReserved;

  factory StockLocation.fromJson(Map<String, dynamic> j) => StockLocation(
        id: '${j['id']}',
        name: _branch(j['name']) ?? '',
        kind: StockLocationKind.fromWire(j['kind']),
        isWebSource: j['isWebSource'] == true,
        isActive: j['isActive'] == true,
        productCount: _int(j['productCount']),
        totalQuantity: _int(j['totalQuantity']),
        totalReserved: _int(j['totalReserved']),
      );
}

class ProductLocationStock {
  ProductLocationStock({
    required this.locationId,
    required this.locationName,
    required this.kind,
    required this.isWebSource,
    required this.hasRow,
    required this.quantity,
    required this.reservedQuantity,
    required this.availableQuantity,
  });

  final String locationId;
  final String locationName;
  final StockLocationKind kind;
  final bool isWebSource;

  /// false: this location never held the product (every number is 0).
  final bool hasRow;
  final int quantity;
  final int reservedQuantity;
  final int availableQuantity;

  factory ProductLocationStock.fromJson(Map<String, dynamic> j) =>
      ProductLocationStock(
        locationId: '${j['locationId']}',
        locationName: _branch(j['locationName']) ?? '',
        kind: StockLocationKind.fromWire(j['kind']),
        isWebSource: j['isWebSource'] == true,
        hasRow: j['hasRow'] == true,
        quantity: _int(j['quantity']),
        reservedQuantity: _int(j['reservedQuantity']),
        availableQuantity: _int(j['availableQuantity']),
      );
}

/// `POST api/admin/stock-transfers` — 1-500 lines, each quantity > 0.
class StockTransferRequest {
  StockTransferRequest({
    required this.fromLocationId,
    required this.toLocationId,
    required this.lines,
    this.note,
  });

  final String fromLocationId;
  final String toLocationId;
  final List<({String productId, int quantity})> lines;
  final String? note;

  Map<String, dynamic> toJson() => {
        'fromLocationId': fromLocationId,
        'toLocationId': toLocationId,
        if (note != null && note!.isNotEmpty) 'note': note,
        'lines': lines
            .map((l) => {'productId': l.productId, 'quantity': l.quantity})
            .toList(),
      };
}

enum BarcodeSymbology {
  ean13(1),
  ean8(2),
  upcA(3),
  itf14(4),
  code128(5),
  code39(6),
  qrCode(7);

  const BarcodeSymbology(this.wire);

  final int wire;
}

/// `GET Product/barcode/{code}` — what the camera scan resolves to.
class BarcodeLookup {
  BarcodeLookup({
    required this.productId,
    required this.name,
    required this.sku,
    required this.price,
    required this.stockAmount,
    required this.packQuantity,
    required this.matchedBy,
    this.discountPrice,
    this.coverImage,
    this.isActive,
    this.variant = const [],
    this.stockPhotos = const [],
  });

  final String productId;
  final String name;
  final String sku;
  final num price;
  final int stockAmount;

  /// A scanned case barcode can stand for N units.
  final int packQuantity;

  /// `barcode` or `sku`.
  final String matchedBy;
  final num? discountPrice;
  final String? coverImage;
  final bool? isActive;
  final List<String> variant;

  /// Staff-only shelf/warehouse pictures of the product, first one first.
  /// Absent on backends older than the stock-photo release, so it reads as
  /// empty rather than as a missing field.
  final List<String> stockPhotos;

  factory BarcodeLookup.fromJson(Map<String, dynamic> j) => BarcodeLookup(
        productId: '${j['productId']}',
        name: '${j['name'] ?? ''}',
        sku: '${j['sku'] ?? ''}',
        price: (j['price'] ?? 0) as num,
        stockAmount: _int(j['stockAmount']),
        packQuantity: _int(j['packQuantity'], fallback: 1),
        matchedBy: '${j['matchedBy'] ?? 'barcode'}',
        discountPrice: j['discountPrice'] as num?,
        coverImage: j['coverImage'] as String?,
        isActive: j['isActive'] as bool?,
        variant:
            (j['variant'] as List?)?.map((e) => '$e').toList() ?? const [],
        stockPhotos:
            (j['stockPhotos'] as List?)?.map((e) => '$e').toList() ?? const [],
      );
}

int _int(Object? v, {int fallback = 0}) {
  if (v is int) return v;
  if (v is num) return v.round();

  return int.tryParse('$v') ?? fallback;
}

// ---------------------------------------------------------------- movements

/// Why stock changed. The wire sends snake_case strings; anything new to this
/// build lands on [other].
enum StockMovementReason {
  webReserve('web_reserve'),
  webRelease('web_release'),
  webSale('web_sale'),
  posSale('pos_sale'),
  returned('return'),
  reversal('reversal'),
  adminSet('admin_set'),
  adminAdjust('admin_adjust'),
  importExcel('import_excel'),
  importShopify('import_shopify'),
  transferOut('transfer_out'),
  transferIn('transfer_in'),
  finaSync('fina_sync'),
  reconciliation('reconciliation'),
  bundle('bundle'),
  count('count'),
  openingBalance('opening_balance'),
  b2bReserve('b2b_reserve'),
  b2bRelease('b2b_release'),
  b2bSale('b2b_sale'),
  other('other');

  const StockMovementReason(this.wire);

  final String wire;

  static StockMovementReason fromWire(Object? v) =>
      StockMovementReason.values.firstWhere(
        (r) => r.wire == '$v',
        orElse: () => StockMovementReason.other,
      );
}

/// One line of the ledger: `GET api/admin/stock-movements`, newest first.
class StockMovement {
  StockMovement({
    required this.id,
    required this.at,
    required this.productId,
    required this.productName,
    required this.locationId,
    required this.locationName,
    required this.quantityDelta,
    required this.reservedDelta,
    required this.quantityAfter,
    required this.availableAfter,
    required this.reason,
    this.sku,
    this.referenceLabel,
    this.note,
    this.actor,
  });

  final int id;
  final DateTime? at;
  final String productId;
  final String productName;
  final String locationId;
  final String? locationName;

  /// Change of the on-hand quantity, and of the reserved one (web orders
  /// waiting for payment). A pure reservation moves only the second.
  final int quantityDelta;
  final int reservedDelta;
  final int quantityAfter;
  final int availableAfter;
  final StockMovementReason reason;
  final String? sku;

  /// An order's short number, a transfer's route, a count's location and date.
  final String? referenceLabel;
  final String? note;
  final String? actor;

  factory StockMovement.fromJson(Map<String, dynamic> j) => StockMovement(
        id: _int(j['id']),
        at: DateTime.tryParse('${j['at']}'),
        productId: '${j['productId']}',
        productName: '${j['productName'] ?? ''}',
        locationId: '${j['locationId']}',
        locationName: _branch(j['locationName']),
        quantityDelta: _int(j['quantityDelta']),
        reservedDelta: _int(j['reservedDelta']),
        quantityAfter: _int(j['quantityAfter']),
        availableAfter: _int(j['availableAfter']),
        reason: StockMovementReason.fromWire(j['reason']),
        sku: j['sku'] as String?,
        referenceLabel: j['referenceLabel'] as String?,
        note: j['note'] as String?,
        actor: j['actor'] as String?,
      );
}

// ---------------------------------------------------------------- transfers

class StockTransferLine {
  StockTransferLine({
    required this.productId,
    required this.quantity,
    this.productName,
    this.sku,
  });

  final String productId;
  final int quantity;
  final String? productName;
  final String? sku;

  factory StockTransferLine.fromJson(Map<String, dynamic> j) =>
      StockTransferLine(
        productId: '${j['productId']}',
        quantity: _int(j['quantity']),
        productName: j['productName'] as String?,
        sku: j['sku'] as String?,
      );
}

/// A move that already happened: `GET api/admin/stock-transfers`.
class StockTransfer {
  StockTransfer({
    required this.id,
    required this.fromLocationId,
    required this.toLocationId,
    required this.createdAt,
    required this.totalQuantity,
    required this.lines,
    this.fromLocationName,
    this.toLocationName,
    this.note,
    this.createdBy,
  });

  final String id;
  final String fromLocationId;
  final String toLocationId;
  final DateTime? createdAt;
  final int totalQuantity;
  final List<StockTransferLine> lines;
  final String? fromLocationName;
  final String? toLocationName;
  final String? note;
  final String? createdBy;

  factory StockTransfer.fromJson(Map<String, dynamic> j) => StockTransfer(
        id: '${j['id']}',
        fromLocationId: '${j['fromLocationId']}',
        toLocationId: '${j['toLocationId']}',
        createdAt: DateTime.tryParse('${j['createdAt']}'),
        totalQuantity: _int(j['totalQuantity']),
        lines: (j['lines'] as List? ?? const [])
            .map((e) =>
                StockTransferLine.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        fromLocationName: _branch(j['fromLocationName']),
        toLocationName: _branch(j['toLocationName']),
        note: j['note'] as String?,
        createdBy: j['createdBy'] as String?,
      );
}

// ---------------------------------------------------------------- counts

enum StockCountStatus {
  draft,
  applied;

  static StockCountStatus fromWire(Object? v) =>
      '$v' == 'applied' ? StockCountStatus.applied : StockCountStatus.draft;
}

/// A count sheet's header row: `GET api/admin/stock-counts`.
class StockCountSummary {
  StockCountSummary({
    required this.id,
    required this.locationId,
    required this.status,
    required this.createdAt,
    required this.lines,
    required this.counted,
    required this.differences,
    this.locationName,
    this.categoryName,
    this.note,
    this.appliedAt,
  });

  final String id;
  final String locationId;
  final StockCountStatus status;
  final DateTime? createdAt;

  /// Products on the sheet, how many have a number against them, and how many
  /// of those differ from what the system holds.
  final int lines;
  final int counted;
  final int differences;
  final String? locationName;
  final String? categoryName;
  final String? note;
  final DateTime? appliedAt;

  bool get isDraft => status == StockCountStatus.draft;

  factory StockCountSummary.fromJson(Map<String, dynamic> j) =>
      StockCountSummary(
        id: '${j['id']}',
        locationId: '${j['locationId']}',
        status: StockCountStatus.fromWire(j['status']),
        createdAt: DateTime.tryParse('${j['createdAt']}'),
        lines: _int(j['lines']),
        counted: _int(j['counted']),
        differences: _int(j['differences']),
        locationName: _branch(j['locationName']),
        categoryName: j['categoryName'] as String?,
        note: j['note'] as String?,
        appliedAt: DateTime.tryParse('${j['appliedAt']}'),
      );
}

class StockCountLine {
  StockCountLine({
    required this.productId,
    required this.name,
    required this.expected,
    required this.current,
    required this.reserved,
    required this.moved,
    this.sku,
    this.barcode,
    this.image,
    this.counted,
    this.difference,
  });

  final String productId;
  final String name;

  /// What the system held when the line was counted (or added), and what it
  /// holds right now — the two differ when the shelf [moved] since.
  final int expected;
  final int current;
  final int reserved;

  /// A sale or a transfer touched this product after it was counted: review
  /// before applying.
  final bool moved;
  final String? sku;
  final String? barcode;
  final String? image;

  /// Null until somebody counts it.
  final int? counted;
  final int? difference;

  bool get isCounted => counted != null;

  factory StockCountLine.fromJson(Map<String, dynamic> j) => StockCountLine(
        productId: '${j['productId']}',
        name: '${j['name'] ?? ''}',
        expected: _int(j['expected']),
        current: _int(j['current']),
        reserved: _int(j['reserved']),
        moved: j['moved'] == true,
        sku: j['sku'] as String?,
        barcode: j['barcode'] as String?,
        image: j['image'] as String?,
        counted: j['counted'] == null ? null : _int(j['counted']),
        difference: j['difference'] == null ? null : _int(j['difference']),
      );
}

/// The sheet with its lines: `GET api/admin/stock-counts/{id}`.
class StockCountView {
  StockCountView({required this.count, required this.lines});

  final StockCountSummary count;
  final List<StockCountLine> lines;

  factory StockCountView.fromJson(Map<String, dynamic> j) => StockCountView(
        count: StockCountSummary.fromJson(
          (j['count'] as Map).cast<String, dynamic>(),
        ),
        lines: (j['lines'] as List? ?? const [])
            .map((e) =>
                StockCountLine.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}

/// `POST …/{id}/scan` — the server does the tally, pack quantities included.
class StockCountScanResult {
  StockCountScanResult({
    required this.line,
    required this.added,
    required this.newLine,
  });

  final StockCountLine line;
  final int added;
  final bool newLine;

  factory StockCountScanResult.fromJson(Map<String, dynamic> j) =>
      StockCountScanResult(
        line:
            StockCountLine.fromJson((j['line'] as Map).cast<String, dynamic>()),
        added: _int(j['added']),
        newLine: j['newLine'] == true,
      );
}

/// What `POST …/{id}/apply` wrote.
class StockCountApplyResult {
  StockCountApplyResult({
    required this.applied,
    required this.unchanged,
    required this.skipped,
  });

  final int applied;
  final int unchanged;
  final int skipped;

  factory StockCountApplyResult.fromJson(Map<String, dynamic> j) =>
      StockCountApplyResult(
        applied: _int(j['applied']),
        unchanged: _int(j['unchanged']),
        skipped: _int(j['skipped']),
      );
}

/// One line of `PUT …/{id}/lines`. `counted` is absolute, which is what makes
/// the save safe to replay out of the offline queue; `clear` un-counts a line.
class StockCountLineInput {
  StockCountLineInput({
    required this.productId,
    this.counted,
    this.clear = false,
  });

  final String productId;
  final int? counted;
  final bool clear;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        if (clear) 'clear': true else 'counted': counted ?? 0,
      };
}

// ------------------------------------------------- stock table (overview)

/// What the balances list asks the server for. `all` sends nothing.
enum StockStatusFilter {
  all(null),
  low('low'),
  out('out');

  const StockStatusFilter(this.wire);

  final String? wire;
}

enum StockListSort { name, most, least }

/// The balances list's detailed filter, on top of the branch and the status.
class StockListFilter {
  const StockListFilter({
    this.categoryIds = const [],
    this.brandIds = const [],
    this.minQuantity,
    this.maxQuantity,
    this.reservedOnly = false,
    this.noPhotoOnly = false,
    this.isActive,
    this.sort = StockListSort.name,
  });

  /// A category brings its subcategories with it.
  final List<String> categoryIds;
  final List<String> brandIds;

  /// Both ends included, against the number the row shows.
  final int? minQuantity;
  final int? maxQuantity;
  final bool reservedOnly;
  final bool noPhotoOnly;
  final bool? isActive;
  final StockListSort sort;

  /// What the badge counts. Sort changes order, not membership.
  int get activeCount => [
    categoryIds.isNotEmpty,
    brandIds.isNotEmpty,
    minQuantity != null || maxQuantity != null,
    reservedOnly,
    noPhotoOnly,
    isActive != null,
  ].where((on) => on).length;

  /// The endpoint takes one brand, one category and name order; anything more
  /// is worked out on the phone.
  bool get serverCanAnswer =>
      categoryIds.length <= 1 &&
      brandIds.length <= 1 &&
      minQuantity == null &&
      maxQuantity == null &&
      !reservedOnly &&
      !noPhotoOnly &&
      isActive == null &&
      sort == StockListSort.name;

  /// Same key, same list.
  String get key => [
    categoryIds.join(','),
    brandIds.join(','),
    minQuantity,
    maxQuantity,
    reservedOnly,
    noPhotoOnly,
    isActive,
    sort.name,
  ].join('|');

  /// [locationId] null judges the total over every branch.
  bool matches(StockOverviewRow row, String? locationId) {
    final units = row.unitsAt(locationId);
    final reserved = locationId == null
        ? row.reserved
        : row.cellAt(locationId)?.reserved ?? 0;

    return (minQuantity == null || units >= minQuantity!) &&
        (maxQuantity == null || units <= maxQuantity!) &&
        (!reservedOnly || reserved > 0) &&
        (!noPhotoOnly || (row.image ?? '').isEmpty) &&
        (isActive == null || row.isActive == isActive);
  }
}

/// One product's numbers at one location. `hasRow` false: the location never
/// held it, every number is 0.
class StockOverviewCell {
  StockOverviewCell({
    required this.locationId,
    required this.hasRow,
    required this.quantity,
    required this.reserved,
    required this.available,
  });

  final String locationId;
  final bool hasRow;
  final int quantity;
  final int reserved;
  final int available;

  factory StockOverviewCell.fromJson(Map<String, dynamic> j) =>
      StockOverviewCell(
        locationId: '${j['locationId']}',
        hasRow: j['hasRow'] == true,
        quantity: _int(j['quantity']),
        reserved: _int(j['reserved']),
        available: _int(j['available']),
      );
}

/// A row of `GET api/admin/stock-locations/stock` — the web admin's stock
/// table, which is the only stock read that carries the product's picture and
/// SKU alongside the per-branch numbers.
class StockOverviewRow {
  StockOverviewRow({
    required this.productId,
    required this.name,
    required this.cells,
    required this.isActive,
    this.sku,
    this.barcode,
    this.image,
    this.categoryName,
    this.brandName,
  });

  final String productId;
  final String name;

  /// One per location that holds stock, in the page's location order.
  final List<StockOverviewCell> cells;
  final bool isActive;
  final String? sku;
  final String? barcode;
  final String? image;
  final String? categoryName;
  final String? brandName;

  /// Pooled across every branch — what the list shows when no branch is
  /// picked.
  int get available => cells.fold(0, (sum, cell) => sum + cell.available);

  int get reserved => cells.fold(0, (sum, cell) => sum + cell.reserved);

  /// The branches that actually hold units of it, biggest first.
  List<StockOverviewCell> get stockedAt {
    final held = cells.where((cell) => cell.available != 0).toList()
      ..sort((a, b) => b.available.compareTo(a.available));

    return held;
  }

  StockOverviewCell? cellAt(String locationId) =>
      cells.where((cell) => cell.locationId == locationId).firstOrNull;

  /// The number to show for a branch, or the total when none is picked.
  int unitsAt(String? locationId) =>
      locationId == null ? available : cellAt(locationId)?.available ?? 0;

  factory StockOverviewRow.fromJson(Map<String, dynamic> j) => StockOverviewRow(
        productId: '${j['productId']}',
        name: '${j['name'] ?? ''}',
        cells: (j['cells'] as List? ?? const [])
            .map((e) =>
                StockOverviewCell.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        isActive: j['isActive'] != false,
        sku: j['sku'] as String?,
        barcode: j['barcode'] as String?,
        image: j['image'] as String?,
        categoryName: j['categoryName'] as String?,
        brandName: j['brandName'] as String?,
      );
}
