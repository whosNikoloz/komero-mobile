import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/net/api_client.dart';
import '../core/net/offline_queue.dart';
import '../core/prefs.dart';
import '../core/session.dart';
import '../models/excel.dart';
import '../models/inventory.dart';
import '../models/me.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/recognition.dart';
import '../models/stats.dart';

// ─────────────────────────────────────────────────────────────── auth

class AuthRepository {
  AuthRepository(this._api);

  final KomeroApi _api;

  /// `POST /User/login` — the unified operator + customer login, sent at
  /// platform level (`MAIN: 1`, no store header) exactly as the web hub sends
  /// it. The JWT it answers with is tenant-agnostic, so the store is not an
  /// input here: [myStores] asks which stores the account can open, and the
  /// operator never has to know their own domain.
  Future<({String token, String email, String role})> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      'User/login',
      body: {'email': email, 'password': password},
      headers: KomeroApi.mainHeader(1),
    );

    final token = res['token'];

    if (token is! String || token.isEmpty) {
      throw ApiException(401, 'Login did not return a token');
    }

    return (
      token: token,
      email: '${res['email'] ?? email}',
      role: '${res['role'] ?? ''}',
    );
  }

  /// [headers] lets the login screen check a token that is not on the
  /// session yet, which is what keeps a half-finished login out of the
  /// session — see login_screen.dart.
  Future<Me> me({Map<String, String>? headers}) async => Me.fromJson(
    await _api.get<Map<String, dynamic>>('User/me', headers: headers),
  );

  /// Cached-then-fresh. Every screen's permission check waits on this one
  /// answer, so on a cold start it is the request that decides whether the app
  /// draws now or in half a second.
  Stream<Me> meLive() =>
      _api.cached<Map<String, dynamic>>('User/me').map(Me.fromJson);

  /// `GET /Tenant` — the stores this account can open. The backend scopes the
  /// list to the bearer's own tenants, so it is both the store picker's source
  /// and the membership check: an empty list means there is nothing to sign
  /// into.
  ///
  /// [token] is for the login screen, which has a token that is not on the
  /// session yet.
  Future<List<StoreRow>> myStores({String? token}) async {
    final res = await _api.get<List<dynamic>>(
      'Tenant',
      headers: {
        ...KomeroApi.mainHeader(1),
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );

    return res
        .whereType<Map<String, dynamic>>()
        .map(StoreRow.fromJson)
        .where((s) => s.domain.isNotEmpty)
        .toList();
  }

  Future<void> forgotPassword(String email) =>
      _api.post<void>('User/forgot-password', body: {'email': email});
}

/// One row of `GET /Tenant`.
class StoreRow {
  const StoreRow({required this.name, required this.domain, required this.isActive});

  final String name;

  /// Bare host, normalized the way the session stores it.
  final String domain;
  final bool isActive;

  String get displayName => name.isEmpty ? domain : name;

  factory StoreRow.fromJson(Map<String, dynamic> json) => StoreRow(
    name: '${json['name'] ?? ''}',
    domain: SessionController.normalizeDomain('${json['domain'] ?? ''}'),
    isActive: json['isActive'] != false,
  );
}

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(ref.watch(apiProvider)),
);

// ─────────────────────────────────────────────────────────── analytics

class StatsRepository {
  StatsRepository(this._api);

  final KomeroApi _api;

  Future<SummaryStats> summary() async => SummaryStats.fromJson(
    await _api.get<Map<String, dynamic>>('api/statistics/summary'),
  );

  /// Cached-then-fresh, for the two panels Home opens on.
  Stream<SummaryStats> summaryLive() => _api
      .cached<Map<String, dynamic>>('api/statistics/summary')
      .map(SummaryStats.fromJson);

  Stream<DashboardStats> dashboardLive({DateTime? from, DateTime? to}) => _api
      .cached<Map<String, dynamic>>(
        'api/statistics/dashboard',
        query: {
          if (from != null) 'startDate': _d(from),
          if (to != null) 'endDate': _d(to),
        },
      )
      .map(DashboardStats.fromJson);

  Future<DashboardStats> dashboard({DateTime? from, DateTime? to}) async =>
      DashboardStats.fromJson(
        await _api.get<Map<String, dynamic>>(
          'api/statistics/dashboard',
          query: {
            if (from != null) 'startDate': _d(from),
            if (to != null) 'endDate': _d(to),
          },
        ),
      );

  /// Live traffic + conversion funnel.
  Future<BehaviorOverview> behavior({DateTime? from, DateTime? to}) async =>
      BehaviorOverview.fromJson(
        await _api.get<Map<String, dynamic>>(
          'api/admin/behavior/overview',
          query: {
            if (from != null) 'from': _d(from),
            if (to != null) 'to': _d(to),
          },
        ),
      );

  Future<List<SourceRow>> sources({DateTime? from, DateTime? to}) async {
    final res = await _api.get<List<dynamic>>(
      'api/admin/behavior/sources',
      query: {if (from != null) 'from': _d(from), if (to != null) 'to': _d(to)},
    );

    return res
        .map((e) => SourceRow.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  /// What shoppers typed into search — including the terms that found nothing.
  Future<List<SearchTerm>> searches({
    DateTime? from,
    DateTime? to,
    int limit = 30,
  }) async {
    final res = await _api.get<List<dynamic>>(
      'api/admin/behavior/searches',
      query: {
        if (from != null) 'from': _d(from),
        if (to != null) 'to': _d(to),
        'limit': limit,
      },
    );

    return res
        .map((e) => SearchTerm.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  /// Interest per product: views, cart adds and what share of them converted.
  Future<List<ProductBehavior>> productBehavior({
    DateTime? from,
    DateTime? to,
    BehaviorSort sort = BehaviorSort.views,
    int limit = 20,
  }) async {
    final res = await _api.get<List<dynamic>>(
      'api/admin/behavior/products',
      query: {
        if (from != null) 'from': _d(from),
        if (to != null) 'to': _d(to),
        'sort': sort.wire,
        'limit': limit,
      },
    );

    return res
        .map(
          (e) => ProductBehavior.fromJson((e as Map).cast<String, dynamic>()),
        )
        .toList();
  }

  /// What the storefront's AI was asked, which of its surfaces got used, and
  /// whether the visits that used it converted better than the ones that did
  /// not.
  Future<AiUsageReport> aiUsage({DateTime? from, DateTime? to}) async =>
      AiUsageReport.fromJson(
        await _api.get<Map<String, dynamic>>(
          'api/admin/behavior/ai',
          query: {
            if (from != null) 'from': _d(from),
            if (to != null) 'to': _d(to),
          },
        ),
      );

  /// The storefront AI's chats, newest first.
  Future<Paged<AiConversationSummary>> aiConversations({
    DateTime? from,
    DateTime? to,
    AiConversationFilter filter = AiConversationFilter.all,
    String search = '',
    int page = 1,
    int pageSize = 20,
  }) async => Paged.fromJson(
    await _api.get<Map<String, dynamic>>(
      'api/admin/behavior/ai/conversations',
      query: {
        if (from != null) 'from': _d(from),
        if (to != null) 'to': _d(to),
        'filter': filter.wire,
        if (search.isNotEmpty) 'search': search,
        'page': page,
        'pageSize': pageSize,
      },
    ),
    AiConversationSummary.fromJson,
  );

  Future<AiConversation> aiConversation(String id) async =>
      AiConversation.fromJson(
        await _api.get<Map<String, dynamic>>(
          'api/admin/behavior/ai/conversations/${Uri.encodeComponent(id)}',
        ),
      );

  /// Checkouts that were started and never finished.
  Future<Paged<AbandonedSession>> abandonedCheckouts({
    DateTime? from,
    DateTime? to,
    int page = 1,
    int pageSize = 20,
  }) async => Paged.fromJson(
    await _api.get<Map<String, dynamic>>(
      'api/admin/behavior/abandoned-checkouts',
      query: {
        if (from != null) 'from': _d(from),
        if (to != null) 'to': _d(to),
        'page': page,
        'pageSize': pageSize,
      },
    ),
    AbandonedSession.fromJson,
  );

  static String _d(DateTime v) => v.toIso8601String().split('T').first;
}

final statsRepositoryProvider = Provider(
  (ref) => StatsRepository(ref.watch(apiProvider)),
);

// ────────────────────────────────────────────────────────────── orders

class OrderRepository {
  OrderRepository(this._api);

  final KomeroApi _api;

  Future<Paged<OrderSummary>> list({
    int page = 1,
    int pageSize = 20,
    OrderChannel? channel,
  }) async {
    final res = await _api.getOrCached<Map<String, dynamic>>(
      'Order/get-all-orders',
      query: {
        'page': page,
        'pageSize': pageSize,
        if (channel != null) 'channel': channel.wire,
      },
    );

    return Paged.fromJson(_camel(res), OrderSummary.fromJson);
  }

  Future<OrderDetail> byId(String id) async => OrderDetail.fromJson(
    _camel(
      await _api.getOrCached<Map<String, dynamic>>('Order/get-order-by-$id'),
    ),
  );

  /// `GET Order/invoice/{id}` — the order's invoice as a PDF, straight off
  /// dio so the bytes are not pushed through the JSON decoder. The same
  /// interceptor adds the operator token and the store domain.
  Future<({List<int> bytes, String fileName})> invoice(String orderId) async {
    final res = await _api.dio.get<List<int>>(
      'Order/invoice/$orderId',
      options: Options(responseType: ResponseType.bytes),
    );

    final status = res.statusCode ?? 0;

    if (status < 200 || status >= 300) {
      throw ApiException(status, 'Invoice error $status');
    }

    final disposition = res.headers.value('content-disposition') ?? '';
    final match = RegExp('filename="?([^";]+)"?').firstMatch(disposition);

    return (
      bytes: res.data ?? const <int>[],
      fileName: match?.group(1) ?? 'invoice-$orderId.pdf',
    );
  }

  /// `GET Order/get-user-orders` — one customer's orders, newest first. The
  /// same paged envelope as the main list.
  Future<List<OrderSummary>> byCustomer(
    String customerId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      'Order/get-user-orders',
      query: {'userId': customerId, 'page': page, 'pageSize': pageSize},
    );

    return Paged.fromJson(_camel(res), OrderSummary.fromJson).data;
  }

  /// `PUT Order/update-order-status`. The body is PascalCase — the backend does
  /// not camel-case this one. Fulfilment is this call with
  /// `status: shipped` + a tracking number.
  ///
  /// Queued when there is no signal (see [KomeroApi.queuedWrite]): packing a
  /// shelf of orders in a back room should not depend on the back room having
  /// reception. Throws [WriteQueued] in that case, which the screen reports as
  /// saved-and-waiting rather than as a failure.
  Future<void> updateStatus({
    required String orderId,
    required OrderStatus status,
    String? description,
    String? trackingNumber,
    DateTime? estimatedDelivery,
    String? label,
  }) => _api.queuedWrite(
    'PUT',
    'Order/update-order-status',
    label: label ?? orderId,
    body: {
      'OrderId': orderId,
      'Status': status.wire,
      'Description': description,
      'TrackingNumber': trackingNumber,
      'EstimatedDelivery': estimatedDelivery?.toIso8601String(),
    },
  );

  /// `POST api/admin/orders/{id}/refund` — sends a card payment back through
  /// the gateway it was paid with (United Payment, BOG or Flitt). Guarded
  /// write: call it once with `dryRun: true`, show the summary, then call it
  /// again with `dryRun: false` and the `confirmToken` the dry run returned.
  ///
  /// Leave [amount] null to refund everything left on the payment. A full
  /// refund moves the order to Refunded (stock back on sale, sales reversed,
  /// customer emailed); a partial one leaves the status and marks the payment
  /// `PartialReturned`.
  ///
  /// Money first, order second: nothing is recorded until the gateway answers,
  /// which for BOG means waiting on the bank for up to ~20s.
  Future<RefundResult> refund({
    required String orderId,
    required bool dryRun,
    num? amount,
    String? reason,
    String? confirmToken,
  }) async => RefundResult.fromJson(
    await _api.post<Map<String, dynamic>>(
      'api/admin/orders/$orderId/refund',
      body: {
        'amount': ?amount,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
        'dryRun': dryRun,
        'confirmToken': ?confirmToken,
      },
    ),
  );

  /// The backend answers some order routes in PascalCase. Only the top level
  /// and the known nested lists need normalising for our parsers.
  static Map<String, dynamic> _camel(Map<String, dynamic> src) {
    Object? walk(Object? v) {
      if (v is Map) {
        return {
          for (final e in v.entries) _lowerFirst('${e.key}'): walk(e.value),
        };
      }
      if (v is List) return v.map(walk).toList();

      return v;
    }

    return walk(src) as Map<String, dynamic>;
  }

  static String _lowerFirst(String s) =>
      s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
}

final orderRepositoryProvider = Provider(
  (ref) => OrderRepository(ref.watch(apiProvider)),
);

// ─────────────────────────────────────────────────────────── inventory

class StockRepository {
  StockRepository(this._api);

  final KomeroApi _api;

  Future<List<ProductStock>> all({String? locationId}) =>
      _stocks('Stock/get-all-stocks', locationId);

  /// Cached-then-fresh, for the inventory tab's three filters.
  Stream<List<ProductStock>> allLive({String? locationId}) =>
      _stocksLive('Stock/get-all-stocks', locationId);

  Stream<List<ProductStock>> lowStockLive({
    int threshold = 10,
    String? locationId,
  }) => _stocksLive('Stock/low-stock/$threshold', locationId);

  Stream<List<ProductStock>> outOfStockLive({String? locationId}) =>
      _stocksLive('Stock/out-of-stock', locationId);

  Future<List<ProductStock>> lowStock({
    int threshold = 10,
    String? locationId,
  }) => _stocks('Stock/low-stock/$threshold', locationId);

  Future<List<ProductStock>> outOfStock({String? locationId}) =>
      _stocks('Stock/out-of-stock', locationId);

  Future<ProductStock> forProduct(
    String productId, {
    String? locationId,
  }) async => ProductStock.fromJson(
    await _api.get<Map<String, dynamic>>(
      'Stock/get-stock/$productId',
      query: _loc(locationId),
    ),
  );

  /// Sets the exact on-hand quantity. Body is a bare number, not an object.
  ///
  /// Queued when there is no signal: a count is "the shelf holds 14", which
  /// means the same whenever it lands.
  Future<void> setQuantity(
    String productId,
    int quantity, {
    String? locationId,
    String? label,
  }) => _api.queuedWrite(
    'PUT',
    'Stock/update-stock/$productId',
    label: label ?? productId,
    body: quantity,
    query: _loc(locationId),
  );

  /// Sent straight out rather than queued. A delta applied twice is a
  /// different shelf: +5 that lands twice is +10, and nothing in a replay can
  /// tell the two apart. Use [setQuantity] for work that has to survive a
  /// dead signal.
  Future<void> addQuantity(String productId, int delta, {String? locationId}) =>
      _api.post<void>(
        'Stock/add-stock/$productId',
        body: delta,
        query: _loc(locationId),
      );

  Future<void> removeQuantity(
    String productId,
    int delta, {
    String? locationId,
  }) => _api.post<void>(
    'Stock/remove-stock/$productId',
    body: delta,
    query: _loc(locationId),
  );

  Future<List<ProductStock>> _stocks(String path, String? locationId) async =>
      _parseStocks(
        await _api.get<List<dynamic>>(path, query: _loc(locationId)),
      );

  Stream<List<ProductStock>> _stocksLive(String path, String? locationId) =>
      _api
          .cached<List<dynamic>>(path, query: _loc(locationId))
          .map(_parseStocks);

  static List<ProductStock> _parseStocks(List<dynamic> res) => res
      .map((e) => ProductStock.fromJson((e as Map).cast<String, dynamic>()))
      .toList();

  static Map<String, dynamic>? _loc(String? id) =>
      id == null ? null : {'locationId': id};
}

final stockRepositoryProvider = Provider(
  (ref) => StockRepository(ref.watch(apiProvider)),
);

/// Multi-location: locations, per-product breakdown and transfers.
/// Every route needs the `products.manage` permission.
class LocationRepository {
  LocationRepository(this._api);

  final KomeroApi _api;

  /// Cached-then-fresh: locations change about once a year, and the inventory
  /// tab cannot draw its location switch until they land.
  Stream<List<StockLocation>> listLive() => _api
      .cached<List<dynamic>>('api/admin/stock-locations')
      .map(
        (res) => res
            .map(
              (e) => StockLocation.fromJson((e as Map).cast<String, dynamic>()),
            )
            .toList(),
      );

  /// Where stock can be sent: every active location, names only. The list above
  /// holds just the branches the user works with, but a transfer may go to any.
  Future<List<StockLocation>> destinations() async =>
      (await _api.getOrCached<List<dynamic>>(
        'api/admin/stock-locations/names',
      ))
          .map((e) => (e as Map).cast<String, dynamic>())
          .map(StockLocation.fromJson)
          .where((e) => e.isActive && e.holdsStock)
          .toList();

  Future<List<ProductLocationStock>> forProduct(String productId) async =>
      _parseProductStock(
        await _api.get<List<dynamic>>(
          'api/admin/stock-locations/products/$productId',
        ),
      );

  /// Cached-then-fresh, for the sheet a scan opens: scanning the same shelf
  /// twice in a morning is the normal case, and the second one should not
  /// wait on a round trip to say what it said the first time.
  Stream<List<ProductLocationStock>> forProductLive(String productId) => _api
      .cached<List<dynamic>>('api/admin/stock-locations/products/$productId')
      .map(_parseProductStock);

  static List<ProductLocationStock> _parseProductStock(List<dynamic> res) => res
      .map(
        (e) =>
            ProductLocationStock.fromJson((e as Map).cast<String, dynamic>()),
      )
      .toList();

}

final locationRepositoryProvider = Provider(
  (ref) => LocationRepository(ref.watch(apiProvider)),
);

// ──────────────────────────────────────────────────────────── barcodes

class BarcodeRepository {
  BarcodeRepository(this._api);

  final KomeroApi _api;

  /// Resolves a scanned code. Falls back to an SKU match — `matchedBy` says
  /// which, and `packQuantity` is how many units one scan represents.
  Future<BarcodeLookup> lookup(String code) async => BarcodeLookup.fromJson(
    await _api.get<Map<String, dynamic>>(
      'Product/barcode/${Uri.encodeComponent(code)}',
    ),
  );

  /// One-shot scan-and-adjust: `delta` is signed, so -1 counts an item out.
  Future<BarcodeLookup> adjustStock(String code, int delta) async =>
      BarcodeLookup.fromJson(
        await _api.post<Map<String, dynamic>>(
          'Product/barcode/${Uri.encodeComponent(code)}/stock',
          body: {'delta': delta},
        ),
      );

  Future<void> addBarcode(
    String productId, {
    required String value,
    BarcodeSymbology? symbology,
    int packQuantity = 1,
    bool isPrimary = false,
  }) => _api.post<void>(
    'Product/$productId/barcodes',
    body: {
      'value': value,
      if (symbology != null) 'symbology': symbology.wire,
      'packQuantity': packQuantity,
      'isPrimary': isPrimary,
    },
  );
}

final barcodeRepositoryProvider = Provider(
  (ref) => BarcodeRepository(ref.watch(apiProvider)),
);

// ────────────────────────────────────────────────────── camera search

/// Names products from a camera picture. The recognition is the server's; the
/// app only sends pictures.
class RecognitionRepository {
  RecognitionRepository(this._api);

  final KomeroApi _api;

  /// Whether this store has it switched on and has photos to compare with.
  Future<bool> ready() async {
    final res = await _api.get<Map<String, dynamic>>(
      'Product/recognize/status',
    );

    return res['enabled'] == true && res['ready'] == true;
  }

  Future<List<RecognizedItem>> recognize(
    Uint8List jpeg, {
    required bool several,
  }) async {
    final res = await _api.postWithin<Map<String, dynamic>>(
      const Duration(seconds: 10),
      'Product/recognize',
      query: {'mode': several ? 'several' : 'one'},
      body: FormData.fromMap({'file': cameraJpeg(jpeg)}),
    );

    return [
      for (final e in (res['items'] as List).whereType<Map>())
        RecognizedItem.fromJson(e.cast<String, dynamic>()),
    ];
  }

  static MultipartFile cameraJpeg(Uint8List jpeg) => MultipartFile.fromBytes(
    jpeg,
    filename: 'camera.jpg',
    contentType: DioMediaType('image', 'jpeg'),
  );
}

final recognitionRepositoryProvider = Provider(
  (ref) => RecognitionRepository(ref.watch(apiProvider)),
);

// ──────────────────────────────────────────────────────────── catalog

class ProductRepository {
  ProductRepository(this._api);

  /// How many products one request asks for. The list pages by it, and a
  /// short page is what tells the list there is nothing left to fetch.
  static const pageSize = 50;

  final KomeroApi _api;

  Future<List<Product>> page({
    int page = 1,
    int pageSize = 20,
    ProductSort sort = ProductSort.nameAsc,
  }) async {
    final res = await _api.get<dynamic>(
      'Product/get-all-products',
      query: {
        'page': page,
        'pageSize': pageSize,
        'sortColumn': sort.column,
        'sortOrder': sort.order,
      },
    );

    // The route answers a bare array on some tenants and a paged envelope on
    // others; accept both rather than guessing.
    return _unwrap(res);
  }

  /// Cached-then-fresh version of [page] — the products tab's default view.
  Stream<List<Product>> pageLive({
    int page = 1,
    int pageSize = 20,
    ProductSort sort = ProductSort.nameAsc,
  }) => _api
      .cached<dynamic>(
        'Product/get-all-products',
        query: {
          'page': page,
          'pageSize': pageSize,
          'sortColumn': sort.column,
          'sortOrder': sort.order,
        },
      )
      .map(_unwrap);

  /// What the products tab watches. Only the unfiltered, unsearched view is
  /// cached — it is the one an operator opens the tab on, and the one they open
  /// it on again tomorrow. A search or a filter is a question about right now,
  /// and answering it out of yesterday's page would be a wrong answer rather
  /// than a stale one.
  Stream<List<Product>> browseLive({
    String query = '',
    ProductFilter filter = const ProductFilter(),
  }) => filter.isEmpty && query.trim().length < 2
      ? pageLive(pageSize: pageSize, sort: filter.sort)
      : Stream.fromFuture(browse(query: query, filter: filter));

  Future<Product> byId(String id) async => Product.fromJson(
    await _api.get<Map<String, dynamic>>('Product/get-products-by-$id'),
  );

  /// Missing ids are simply absent from the answer.
  Future<List<Product>> byIds(List<String> ids) async => [
    for (final j in await _api.get<List<dynamic>>(
      'Product/get-products-by-ids',
      query: {'ids': ids},
    ))
      Product.fromJson((j as Map).cast<String, dynamic>()),
  ];

  Future<Product> bySku(String sku) async => Product.fromJson(
    await _api.get<Map<String, dynamic>>('Product/sku/$sku'),
  );

  Future<List<Product>> search(
    String term, {
    ProductSort sort = ProductSort.nameAsc,
    int page = 1,
    int pageSize = ProductRepository.pageSize,
  }) async {
    final res = await _api.get<dynamic>(
      'Product/get-product-by-searching',
      query: {
        'searchTerm': term,
        'sortColumn': sort.column,
        'sortOrder': sort.order,
        'page': page,
        'pageSize': pageSize,
      },
    );

    return _unwrap(res);
  }

  /// `POST Product/get-products-by-filtering` — category, brand, stock status
  /// and the promo flags. The filter travels in the body; paging and sorting
  /// in the query string.
  ///
  /// The endpoint takes no search term, so a text query combined with a filter
  /// is narrowed on the client (see [ProductRepository.browse]).
  Future<List<Product>> filter(
    ProductFilter filter, {
    int page = 1,
    int pageSize = ProductRepository.pageSize,
  }) async {
    final res = await _api.post<dynamic>(
      'Product/get-products-by-filtering',
      body: filter.toJson(),
      query: {
        'page': page,
        'pageSize': pageSize,
        'sortColumn': filter.sort.column,
        'sortOrder': filter.sort.order,
      },
    );

    return _unwrap(res);
  }

  /// The one call the product list makes, picking the endpoint that can
  /// actually answer the question being asked.
  Future<List<Product>> browse({
    String query = '',
    ProductFilter filter = const ProductFilter(),
    int page = 1,
  }) async {
    final term = query.trim();

    if (filter.isEmpty) {
      return term.length >= 2
          ? search(term, page: page, sort: filter.sort)
          : this.page(page: page, pageSize: pageSize, sort: filter.sort);
    }

    final byPercent = filter.discount != null;
    final filtered = byPercent
        ? await discounted(filter)
        : await this.filter(filter, page: page);

    List<Product> turn(List<Product> all) => byPercent
        ? all.skip((page - 1) * pageSize).take(pageSize).toList()
        : all;

    if (term.length < 2) return turn(filtered);

    // No server-side way to combine the two, so the text narrows the filtered
    // page in memory. Good enough for a phone's page size; if a tenant's
    // catalog outgrows it, the endpoint needs a searchTerm.
    final needle = term.toLowerCase();

    return turn(
      filtered
          .where(
            (p) =>
                p.name.toLowerCase().contains(needle) ||
                (p.sku?.toLowerCase().contains(needle) ?? false),
          )
          .toList(),
    );
  }

  /// Every product [filter] matches, down to its discount range.
  // ponytail: reads all the discounted products, 200 a request, on every page
  // turn; drop this when the endpoint takes a discount percent.
  Future<List<Product>> discounted(ProductFilter filter) async {
    final all = <String, Product>{};
    var fullPage = 0;

    for (var page = 1; ; page++) {
      final rows = await this.filter(filter, page: page, pageSize: 200);
      final before = all.length;

      for (final p in rows) {
        all[p.id] = p;
      }

      // Page one's own length, since some tenants cap the size asked for.
      // Nothing new means the server is repeating itself.
      if (page == 1) fullPage = rows.length;
      if (rows.length < fullPage || all.length == before) break;
    }

    return [
      for (final p in all.values)
        if (filter.discount?.holds(discountPercent(p.price, p.discountPrice)) ??
            true)
          p,
    ];
  }

  static List<Product> _unwrap(dynamic res) {
    final list = res is List ? res : (res['data'] ?? res['items'] ?? const []);

    return (list as List)
        .map((e) => Product.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<String> create(Map<String, dynamic> body) async =>
      '${await _api.post<dynamic>('Product/add-product', body: body)}';

  Future<void> update(Map<String, dynamic> body) =>
      _api.put<void>('Product/update-product', body: body);

  /// `POST Product/bulk-update` — one change for up to [maxBulk] products at
  /// once, the same call the web admin's selection bar makes. Exactly one of
  /// visibility, category or price per request; the server rejects a body
  /// that carries two.
  ///
  /// Returns how many rows it actually changed and the ids it could not find.
  Future<({int updated, List<String> notFound})> bulkUpdate(
    List<String> productIds,
    BulkProductChange change,
  ) async {
    final res = await _api.post<Map<String, dynamic>>(
      'Product/bulk-update',
      body: {'productIds': productIds, ...change.toJson()},
    );

    return (
      updated: (res['updated'] as num?)?.toInt() ?? productIds.length,
      notFound: ((res['notFound'] as List?) ?? const [])
          .map((e) => '$e')
          .toList(),
    );
  }

  /// `POST Product/images` — multipart with `id`, repeated `files`, and an
  /// optional `coverIndex`. This is what the web admin proxies to.
  Future<List<ProductImage>> uploadImages({
    required String productId,
    required List<MultipartFile> files,
    int? coverIndex,
  }) async {
    final form = FormData();

    form.fields.add(MapEntry('id', productId));

    if (coverIndex != null && coverIndex >= 0) {
      form.fields.add(MapEntry('coverIndex', '$coverIndex'));
    }

    for (final f in files) {
      form.files.add(MapEntry('files', f));
    }

    final res = await _api.post<List<dynamic>>('Product/images', body: form);

    return res
        .map((e) => ProductImage.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  /// `GET Product/get-all-images-by-product-{id}`.
  Future<List<ProductImage>> images(String productId) async {
    final res = await _api.get<List<dynamic>>(
      'Product/get-all-images-by-product-$productId',
    );

    return res
        .map((e) => ProductImage.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  /// `DELETE Product/delete-image-{key}-by-product-{id}`. The API does not
  /// say whether `key` is the image's id or its stored path, so this tries
  /// the id, checks the product's images, and falls back to the path.
  /// Returns what the product has left.
  Future<List<ProductImage>> deleteImage(
    String productId,
    ProductImage image,
  ) async {
    bool gone(List<ProductImage> left) =>
        !left.any((i) => i.id == image.id && i.imagePath == image.imagePath);

    for (final key in [image.id, image.imagePath]) {
      if (key.isEmpty) continue;

      try {
        await _api.delete<void>(
          'Product/delete-image-${Uri.encodeComponent(key)}-by-product-$productId',
        );
      } on ApiException catch (e) {
        if (e.status != 400 && e.status != 404) rethrow;
      }

      final left = await images(productId);

      if (gone(left)) return left;
    }

    throw StateError('image was not deleted');
  }

  /// `position` is the image's index, not its id.
  Future<void> setCoverImage(String productId, int position) =>
      _api.put<void>('Product/$productId/set-cover-image/$position');

  /// `PUT Product/{id}/set-cover-image/{key}`. Like delete, the API does not
  /// say what `key` is: this tries the position the server has it at, then
  /// the id, checking after each. Returns the product's images afterwards.
  Future<List<ProductImage>> makeCover(
    String productId,
    ProductImage image,
  ) async {
    final before = await images(productId)
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final position = before.indexWhere((i) => i.id == image.id);

    bool done(List<ProductImage> now) =>
        now.any((i) => i.id == image.id && i.isCover);

    for (final key in [if (position >= 0) '$position', image.id]) {
      try {
        await _api.put<void>(
          'Product/$productId/set-cover-image/${Uri.encodeComponent(key)}',
        );
      } on ApiException catch (e) {
        if (e.status != 400 && e.status != 404) rethrow;
      }

      final now = await images(productId);

      if (done(now)) return now;
    }

    throw StateError('cover was not set');
  }



  /// Cached-then-fresh. Every filter sheet and every product form opens on
  /// these two lists, they are the same lists all day, and a sheet that cannot
  /// draw until they arrive is a sheet that opens empty.
  Stream<List<NamedRef>> categoriesLive() =>
      _api.cached<List<dynamic>>('Category/get-all-categories').map(_refs);

  Stream<List<NamedRef>> brandsLive() =>
      _api.cached<List<dynamic>>('Brand/get-all-brands').map(_refs);

  static List<NamedRef> _refs(List<dynamic> res) =>
      res.map((e) => NamedRef.fromJson(e as Map)).toList();
}

/// The catalog around the products: categories, brands and variant groups.
///
/// The update endpoints replace the whole record rather than patching it, so
/// every edit reads the current one first and sends it back changed — exactly
/// what the web admin does. Skipping that read would blank every field the
/// phone does not show.
class CatalogRepository {
  CatalogRepository(this._api);

  final KomeroApi _api;

  Future<Map<String, dynamic>> category(String id) =>
      _api.get<Map<String, dynamic>>('Category/get-category-by-$id');

  Future<void> saveCategory({
    String? id,
    required String name,
    String description = '',
    String? parentId,
    Map<String, Map<String, String>>? translations,
  }) async {
    if (id == null) {
      await _api.post<dynamic>(
        'Category/add-category',
        body: {
          'name': name,
          'description': description,
          'parentId': ?parentId,
          'translations': ?translations,
          'images': <dynamic>[],
        },
      );

      return;
    }

    final current = await category(id);

    await _api.put<void>(
      'Category/update-category',
      body: {
        ...current,
        'id': id,
        'name': name,
        'description': description,
        // Always written, never merged from `current`: the editor hands back
        // the parent it showed, and null there means "move this to the top
        // level", which a merge would silently drop. Translations are the same
        // story — a language cleared in the sheet has to travel as its absence.
        'parentId': parentId,
        'translations': translations ?? current['translations'],
      },
    );
  }

  /// Deletion is a PUT on this API, not a DELETE.
  Future<void> deleteCategory(String id) =>
      _api.put<void>('Category/delete-category-by-$id');

  Future<Map<String, dynamic>> brand(String id) =>
      _api.get<Map<String, dynamic>>('Brand/get-brand-by-$id');

  /// Brands nest the same way categories do — a sub-brand carries its
  /// parent's id, and the list reads as a tree.
  Future<void> saveBrand({
    String? id,
    required String name,
    String description = '',
    String origin = '',
    String? parentId,
    Map<String, Map<String, String>>? translations,
  }) async {
    if (id == null) {
      await _api.post<dynamic>(
        'Brand/add-brand',
        body: {
          'name': name,
          'origin': origin,
          'description': description,
          'parentId': parentId,
          'translations': ?translations,
          'images': <dynamic>[],
        },
      );

      return;
    }

    final current = await brand(id);

    await _api.put<void>(
      'Brand/update-brand',
      body: {
        ...current,
        'id': id,
        'name': name,
        'description': description,
        'origin': origin,
        'parentId': parentId,
        'translations': translations ?? current['translations'],
      },
    );
  }

  Future<void> deleteBrand(String id) =>
      _api.put<void>('Brand/delete-brand-by-$id');

  Stream<List<NamedRef>> productGroupsLive() => _api
      .cached<List<dynamic>>('ProductGroup/get-all-product-groups')
      .map((res) => [for (final e in res) NamedRef.fromJson(e as Map)]);

  Future<void> createProductGroup(String name) => _api.post<dynamic>(
    'ProductGroup/create-product-group',
    body: {'name': name},
  );
}

// ─────────────────────────────────────────────────────────────── media

/// One file in the store's media library.
class MediaAsset {
  MediaAsset({
    required this.id,
    required this.url,
    required this.fileName,
    required this.sizeBytes,
    required this.folder,
    required this.contentType,
  });

  factory MediaAsset.fromJson(Map j) => MediaAsset(
    id: '${j['id'] ?? ''}',
    url: '${j['url'] ?? ''}',
    fileName: '${j['fileName'] ?? ''}',
    sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
    folder: '${j['folder'] ?? ''}',
    contentType: '${j['contentType'] ?? ''}',
  );

  final String id;
  final String url;
  final String fileName;
  final int sizeBytes;
  final String folder;
  final String contentType;

  bool get isImage => contentType.startsWith('image/');
}

/// A page of the library and what the store has left: both numbers come back
/// with every page, so the quota bar never costs a second request.
class MediaPage {
  MediaPage({
    required this.items,
    required this.totalCount,
    required this.maxCount,
    required this.totalSizeBytes,
    required this.maxTotalSizeBytes,
  });

  static const pageSize = 40;

  factory MediaPage.fromJson(Map<String, dynamic> j) => MediaPage(
    items: ((j['items'] ?? const []) as List)
        .whereType<Map>()
        .map(MediaAsset.fromJson)
        .toList(),
    totalCount: (j['totalCount'] as num?)?.toInt() ?? 0,
    maxCount: (j['maxCount'] as num?)?.toInt() ?? 0,
    totalSizeBytes: (j['totalSizeBytes'] as num?)?.toInt() ?? 0,
    maxTotalSizeBytes: (j['maxTotalSizeBytes'] as num?)?.toInt() ?? 0,
  );

  final List<MediaAsset> items;
  final int totalCount;
  final int maxCount;
  final int totalSizeBytes;
  final int maxTotalSizeBytes;

  bool get hasMore => items.length >= pageSize;
}

/// Uploads for anything that is not a product gallery photo — the pictures an
/// operator drops into a description.
///
/// `POST Image/upload`, multipart `files` plus an optional `folder`, same as
/// the web admin's `uploadImage` (`commerce/app/api/services/uploadService.ts`).
/// The response has been seen as a bare string, a list, and an object with
/// `url`, `path` or `data`, so all of those are unwrapped here rather than at
/// the call site.
class MediaRepository {
  MediaRepository(this._api);

  final KomeroApi _api;

  Future<String> upload(MultipartFile file, {String? folder}) async {
    final form = FormData();

    form.files.add(MapEntry('files', file));

    if (folder != null) form.fields.add(MapEntry('folder', folder));

    final res = await _api.post<dynamic>('Image/upload', body: form);
    final url = _url(res);

    if (url == null || url.isEmpty) {
      throw const FormatException('Upload returned no URL');
    }

    return url;
  }

  /// `GET Image/assets` — one page of the store's media library, plus the
  /// quota the whole library is measured against.
  Future<MediaPage> assets({String? folder, int page = 1}) async {
    final res = await _api.get<Map<String, dynamic>>(
      'Image/assets',
      query: {
        'page': page,
        'pageSize': MediaPage.pageSize,
        if (folder != null && folder.isNotEmpty) 'folder': folder,
      },
    );

    return MediaPage.fromJson(res);
  }

  /// Permanent, and the API says so three ways: 204 gone, 404 already gone
  /// (same outcome), 400 the blob survived and the row was kept — which is
  /// the only one worth retrying, so it is the only one that throws.
  Future<void> deleteAsset(String id) =>
      _api.delete<void>('Image/assets/${Uri.encodeComponent(id)}');

  static String? _url(Object? res) {
    if (res is String) return res;

    if (res is List) return res.isEmpty ? null : _url(res.first);

    if (res is Map) {
      return _url(res['url'] ?? res['path'] ?? res['data']);
    }

    return null;
  }
}

final mediaRepositoryProvider = Provider(
  (ref) => MediaRepository(ref.watch(apiProvider)),
);

final catalogRepositoryProvider = Provider(
  (ref) => CatalogRepository(ref.watch(apiProvider)),
);

// ────────────────────────────────────────────────────── stock photos

/// Staff-only product pictures: how the product looks in the warehouse or on
/// the shelf.
///
/// A set of its own, deliberately: the public product endpoints never return
/// these, so they can only be read through here (or off a barcode lookup /
/// the POS catalog, which carry the URLs inline). Needs the admin headers and
/// `products.manage` like every other admin route.
class StockPhotoRepository {
  StockPhotoRepository(this._api);

  final KomeroApi _api;

  static String _path(String productId) =>
      'product-stock-photos/${Uri.encodeComponent(productId)}';

  Future<List<StockPhoto>> forProduct(String productId) async =>
      _parse(await _api.get<List<dynamic>>(_path(productId)));

  /// One request for a whole page of products. Products with no stock photo
  /// are simply absent from the answer.
  ///
  /// The endpoint takes at most 500 ids; every caller here pages in 50s, so
  /// the cap is a guard rather than a limit anyone meets.
  Future<Map<String, List<StockPhoto>>> byProducts(
    List<String> productIds,
  ) async {
    if (productIds.isEmpty) return const {};

    final res = await _api.post<Map<String, dynamic>>(
      'product-stock-photos/by-products',
      body: productIds.take(500).toList(),
    );

    return {
      for (final entry in res.entries)
        if (entry.value is List) entry.key: _parse(entry.value as List),
    };
  }

  /// Answers with the product's whole list. Over [StockPhoto.maxPerProduct]
  /// the server answers 400 with a message worth showing as it is.
  Future<List<StockPhoto>> upload({
    required String productId,
    required List<MultipartFile> files,
  }) async {
    final form = FormData();

    for (final f in files) {
      form.files.add(MapEntry('files', f));
    }

    return _parse(await _api.post<List<dynamic>>(_path(productId), body: form));
  }

  /// The first stock photo is the one that stands in for a product with no
  /// web image, in this app and in the POS.
  Future<void> makeFirst(String productId, String photoId) => _api.put<void>(
    '${_path(productId)}/${Uri.encodeComponent(photoId)}/first',
  );

  /// Deletes the file from storage too — there is no undo.
  Future<void> delete(String productId, String photoId) => _api.delete<void>(
    '${_path(productId)}/${Uri.encodeComponent(photoId)}',
  );

  static List<StockPhoto> _parse(List<dynamic> raw) => [
    for (final e in raw.whereType<Map>())
      StockPhoto.fromJson(e.cast<String, dynamic>()),
  ]..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
}

final stockPhotoRepositoryProvider = Provider(
  (ref) => StockPhotoRepository(ref.watch(apiProvider)),
);

final productRepositoryProvider = Provider(
  (ref) => ProductRepository(ref.watch(apiProvider)),
);

/// Categories and brands, cached-then-fresh. One pair of providers for the
/// whole app: the filter sheet, the product form and the catalog editor each
/// used to declare their own, which meant three caches, three requests, and a
/// list that could disagree with itself between two screens.
final categoriesProvider = StreamProvider(
  (ref) => ref.watch(productRepositoryProvider).categoriesLive(),
);

final brandsProvider = StreamProvider(
  (ref) => ref.watch(productRepositoryProvider).brandsLive(),
);

// ─────────────────────────────────────────────────────── inventory ledger

/// The ledger side of inventory: what moved, what was transferred, and the
/// count sheets. The pooled numbers themselves stay in [StockRepository]; this
/// is the history and the paperwork around them.
///
/// Every route lives under `api/admin/*` and needs `products.manage`.
class InventoryRepository {
  InventoryRepository(this._api);

  final KomeroApi _api;

  static const _stock = 'api/admin/stock-locations/stock';
  static const _movements = 'api/admin/stock-movements';
  static const _transfers = 'api/admin/stock-transfer-orders';
  static const _counts = 'api/admin/stock-counts';

  /// The balances table: the product, its picture and SKU, and what each
  /// branch holds — the only stock read that carries all three, which is why
  /// the list uses it rather than `Stock/get-all-stocks`.
  ///
  /// The plain first page is cached-then-fresh, like the products tab: it is
  /// the view an operator opens the tab on. A search, a filter or a second
  /// page is a question about right now, and yesterday's answer to it would be
  /// wrong rather than stale.
  Future<Paged<StockOverviewRow>> stockOverview({
    String? search,
    String? locationId,
    StockStatusFilter status = StockStatusFilter.all,
    StockListFilter filter = const StockListFilter(),
    int lowStock = kDefaultLowStock,
    int page = 1,
    int pageSize = 50,
  }) async {
    final totalStatus = locationId == null && status != StockStatusFilter.all;

    if (!totalStatus && filter.serverCanAnswer) {
      return _overviewPage(
        search,
        locationId,
        status,
        page,
        pageSize,
        lowStock: lowStock,
        categoryId: filter.categoryIds.firstOrNull,
        brandId: filter.brandIds.firstOrNull,
      );
    }

    final key = '$search|$locationId|${status.name}|$lowStock|${filter.key}';

    // Page 1 always reads again; a later page belongs to the list it follows,
    // and a slower answer to an earlier filter may have replaced that.
    var rows = _pooled.rows;

    if (page == 1 || _pooled.key != key) {
      rows = await _pool(search, locationId, status, filter, lowStock);
      _pooled = (key: key, rows: rows);
    }

    return Paged(
      page: page,
      pageSize: pageSize,
      total: rows.length,
      data: rows.skip((page - 1) * pageSize).take(pageSize).toList(),
    );
  }

  /// The rows [_pool] last worked out, for its later pages.
  ({String key, List<StockOverviewRow> rows}) _pooled = (key: '', rows: const []);

  /// The whole answer to a question the endpoint cannot take, narrowed here.
  ///
  /// "Low" or "out" with no branch picked is one of them. The server applies a
  /// status at ANY branch, so a product with 66 in one and none in another
  /// came back as out of stock, which was most of the catalog. Whatever is low
  /// or out in total is so at some branch too, so its answer holds every match.
  // ponytail: reads every candidate, 200 a request; drop this when the
  // endpoint takes several ids, a quantity range and a status on the total.
  Future<List<StockOverviewRow>> _pool(
    String? search,
    String? locationId,
    StockStatusFilter status,
    StockListFilter filter,
    int lowStock,
  ) async {
    final found = <String, StockOverviewRow>{};
    final onSale = await _onSale(filter);

    void keep(List<StockOverviewRow> rows) {
      for (final row in rows) {
        final statusHolds =
            locationId != null ||
            switch (status) {
              StockStatusFilter.all => true,
              StockStatusFilter.out => row.available <= 0,
              StockStatusFilter.low =>
                row.available > 0 && row.available <= lowStock,
            };

        if (statusHolds &&
            filter.matches(row, locationId) &&
            (onSale?.contains(row.productId) ?? true)) {
          found[row.productId] = row;
        }
      }
    }

    final categories = filter.categoryIds.isEmpty
        ? const <String?>[null]
        : filter.categoryIds;
    final brands = filter.brandIds.isEmpty
        ? const <String?>[null]
        : filter.brandIds;

    for (final categoryId in categories) {
      for (final brandId in brands) {
        keep(
          await _everyPage(
            (page, size) => _overviewPage(
              search,
              locationId,
              status,
              page,
              size,
              lowStock: lowStock,
              categoryId: categoryId,
              brandId: brandId,
            ),
          ),
        );
      }
    }

    final rows = found.values.toList();

    // One request comes back in name order already.
    return filter.sort == StockListSort.name &&
            categories.length * brands.length == 1
        ? rows
        : _sorted(rows, filter.sort, locationId);
  }

  /// The products far enough off their price for [filter], or null when it does
  /// not ask. The stock rows have no price, so the catalog says which.
  Future<Set<String>?> _onSale(StockListFilter filter) async {
    if (filter.discount == null) return null;

    final products = await ProductRepository(
      _api,
    ).discounted(ProductFilter(discount: filter.discount));

    return {for (final p in products) p.id};
  }

  static Future<List<T>> _everyPage<T>(
    Future<Paged<T>> Function(int page, int size) read,
  ) async {
    const size = 200;
    const atOnce = 4;
    final first = await read(1, size);
    final pages = (first.total / size).ceil();
    final rows = [...first.data];

    for (var p = 2; p <= pages; p += atOnce) {
      final parts = await Future.wait([
        for (var n = p; n < p + atOnce && n <= pages; n++) read(n, size),
      ]);

      for (final part in parts) {
        rows.addAll(part.data);
      }
    }

    return rows;
  }

  static List<StockOverviewRow> _sorted(
    List<StockOverviewRow> rows,
    StockListSort sort,
    String? locationId,
  ) {
    int byName(StockOverviewRow a, StockOverviewRow b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());

    if (sort == StockListSort.name) return rows..sort(byName);

    final direction = sort == StockListSort.most ? -1 : 1;

    return rows..sort((a, b) {
      final units = a.unitsAt(locationId).compareTo(b.unitsAt(locationId));

      return units == 0 ? byName(a, b) : units * direction;
    });
  }

  Future<Paged<StockOverviewRow>> _overviewPage(
    String? search,
    String? locationId,
    StockStatusFilter status,
    int page,
    int pageSize, {
    required int lowStock,
    String? categoryId,
    String? brandId,
  }) async {
    final term = search?.trim() ?? '';
    final query = {
      if (term.isNotEmpty) 'search': term,
      'locationId': ?locationId,
      'categoryId': ?categoryId,
      'brandId': ?brandId,
      'status': ?status.wire,
      // Always sent: the row's amber colour uses the same number.
      if (status == StockStatusFilter.low) 'threshold': lowStock,
      'page': page,
      'pageSize': pageSize,
    };
    final plain =
        page == 1 &&
        term.isEmpty &&
        locationId == null &&
        categoryId == null &&
        brandId == null &&
        pageSize == 50 &&
        status == StockStatusFilter.all;

    return Paged.fromJson(
      plain
          ? await _api.cachedOnce<Map<String, dynamic>>(_stock, query: query)
          : await _api.get<Map<String, dynamic>>(_stock, query: query),
      StockOverviewRow.fromJson,
    );
  }

  // ---------------------------------------------------------- movements

  /// Newest first. A branch, a product, a reason and a date window all narrow
  /// the same list.
  ///
  /// Answers twice: the copy the last visit left, then the server's.
  Stream<Paged<StockMovement>> movements({
    String? productId,
    String? locationId,
    StockMovementReason? reason,
    int page = 1,
  }) => _api
      .cached<Map<String, dynamic>>(
        _movements,
        query: {
          'productId': ?productId,
          'locationId': ?locationId,
          'reason': ?reason?.wire,
          'page': page,
          'pageSize': 50,
        },
      )
      .map((json) => Paged.fromJson(json, StockMovement.fromJson));

  // ---------------------------------------------------------- transfers

  /// Every transfer the user may see, newest first, one-step ones included.
  /// [locationId] is either end.
  ///
  // ponytail: the endpoint has no status filter, so a picked one reads the
  // whole list and answers in one page; send it as a query once it has.
  Future<Paged<TransferOrder>> transfers({
    String? locationId,
    TransferStatus? status,
    int page = 1,
    int pageSize = 50,
  }) async {
    if (status == null) return _transfersPage(locationId, page, pageSize);

    final rows = [
      for (final transfer in await _everyPage(
        (page, size) => _transfersPage(locationId, page, size),
      ))
        if (transfer.status == status) transfer,
    ];

    return Paged(
      page: 1,
      pageSize: rows.length,
      total: rows.length,
      data: rows,
    );
  }

  /// The first page as the last visit left it, then the server's.
  Stream<Paged<TransferOrder>> transfersLive({String? locationId}) => _api
      .cached<Map<String, dynamic>>(
        _transfers,
        query: {'locationId': ?locationId, 'page': 1, 'pageSize': 50},
      )
      .map((json) => Paged.fromJson(json, TransferOrder.fromJson));

  Future<Paged<TransferOrder>> _transfersPage(
    String? locationId,
    int page,
    int pageSize,
  ) async => Paged.fromJson(
    await _api.getOrCached<Map<String, dynamic>>(
      _transfers,
      query: {
        'locationId': ?locationId,
        'page': page,
        'pageSize': pageSize,
      },
    ),
    TransferOrder.fromJson,
  );

  /// A new, empty order. Nothing moves until the sender has collected it.
  Future<TransferOrder> createTransfer({
    required String fromLocationId,
    required String toLocationId,
    String? note,
  }) async => TransferOrder.fromJson(
    await _api.post<Map<String, dynamic>>(
      _transfers,
      body: {
        'fromLocationId': fromLocationId,
        'toLocationId': toLocationId,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ),
  );

  /// Without a signal, the last copy with what is still parked for it on top,
  /// so a transfer opened again shows what was typed into it.
  Future<TransferOrderView> transfer(String id) async {
    var view = await _api.getOrCached<Map<String, dynamic>>('$_transfers/$id');

    for (final write in OfflineQueue.pending.value) {
      if (write.path.startsWith('$_transfers/$id/')) {
        view = _withWrite(view, (write.body as Map).cast<String, dynamic>());
      }
    }

    return TransferOrderView.fromJson(view);
  }

  /// [view] as the server will have it after a save or a scan ([body]).
  static Map<String, dynamic> _withWrite(
    Map<String, dynamic> view,
    Map<String, dynamic> body,
  ) {
    // A copy: the cache hands out its own object.
    final next = (jsonDecode(jsonEncode(view)) as Map).cast<String, dynamic>();
    final step = body['status'];

    // Typed for a step that is over; the server will refuse it.
    if ((next['transfer'] as Map)['status'] != step) return next;

    final field = switch (step) {
      'draft' => 'ordered',
      'submitted' => 'sent',
      _ => 'arrived',
    };
    final lines = next['lines'] as List;

    if (body['code'] case final code?) {
      final line = lines
          .where((l) => l['barcode'] == code || l['sku'] == code)
          .firstOrNull;

      if (line != null) line[field] = ((line[field] ?? 0) as num) + 1;

      return next;
    }

    for (final write in body['lines'] as List) {
      final id = write['productId'];
      var line = lines.where((l) => l['productId'] == id).firstOrNull;

      // Ordered without a signal: only its id is known until it is sent.
      if (line == null) lines.add(line = <String, dynamic>{'productId': id});

      line[field] = write['quantity'];
    }

    return next;
  }

  /// Keeps the offline copy in step with a save the server took.
  Future<void> _patchCopy(String id, Map<String, dynamic> body) async {
    final copy = await _api.readCached('$_transfers/$id');

    if (copy is Map<String, dynamic>) {
      _api.writeCached('$_transfers/$id', _withWrite(copy, body));
    }
  }

  /// Only while it is a draft; 409 `transfer_not_draft` after.
  Future<void> deleteTransfer(String id) =>
      _api.delete<void>('$_transfers/$id');

  /// The rows a transfer's filter last worked out, for its later pages.
  ({String key, List<StockOverviewRow> rows}) _pooledOrder = (
    key: '',
    rows: const [],
  );

  /// What can be ordered: every product but bundles. [filter]'s quantities and
  /// order are about [senderId], the branch it would come from.
  ///
  /// The server puts what [receiverId] has least of first: that is what a
  /// transfer is usually for. An order picked by hand is left as picked.
  ///
  /// The endpoint takes one brand and the receiver's stock; anything more is
  /// worked out here from the whole answer, as in [stockOverview].
  Future<Paged<StockOverviewRow>> transferProducts(
    String id, {
    required String senderId,
    required String receiverId,
    String? search,
    StockListFilter filter = const StockListFilter(),
    String? receiverStatus,
    int page = 1,
    int pageSize = 50,
  }) async {
    if (filter.serverCanAnswer && filter.categoryIds.isEmpty) {
      return _transferProductsPage(
        id,
        search: search,
        brandId: filter.brandIds.firstOrNull,
        receiverStatus: receiverStatus,
        page: page,
        pageSize: pageSize,
      );
    }

    final key = '$id|$search|$receiverStatus|${filter.key}';
    var rows = _pooledOrder.rows;

    if (page == 1 || _pooledOrder.key != key) {
      // The rows carry no category id, so the stock table says what is in one,
      // subcategories included.
      final inCategory = filter.categoryIds.isEmpty
          ? null
          : {
              for (final row in await _pool(
                search,
                null,
                StockStatusFilter.all,
                StockListFilter(categoryIds: filter.categoryIds),
                kDefaultLowStock,
              ))
                row.productId,
            };
      final onSale = await _onSale(filter);
      final found = <String, StockOverviewRow>{};

      for (final brandId
          in filter.brandIds.isEmpty ? const [null] : filter.brandIds) {
        final part = await _everyPage(
          (page, size) => _transferProductsPage(
            id,
            search: search,
            brandId: brandId,
            receiverStatus: receiverStatus,
            page: page,
            pageSize: size,
          ),
        );

        for (final row in part) {
          if (filter.matches(row, senderId) &&
              (onSale?.contains(row.productId) ?? true) &&
              (inCategory?.contains(row.productId) ?? true)) {
            found[row.productId] = row;
          }
        }
      }

      rows = found.values.toList();

      if (filter.sort != StockListSort.name) {
        rows = _sorted(rows, filter.sort, senderId);
      } else if (filter.brandIds.length > 1) {
        // Several answers, each in the server's order: the same order again.
        rows = _sorted(rows, StockListSort.least, receiverId);
      }

      _pooledOrder = (key: key, rows: rows);
    }

    return Paged(
      page: page,
      pageSize: pageSize,
      total: rows.length,
      data: rows.skip((page - 1) * pageSize).take(pageSize).toList(),
    );
  }

  Future<Paged<StockOverviewRow>> _transferProductsPage(
    String id, {
    required String? search,
    required String? brandId,
    required String? receiverStatus,
    required int page,
    required int pageSize,
  }) async => Paged.fromJson(
    await _api.getOrCached<Map<String, dynamic>>(
      '$_transfers/$id/products',
      query: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'brandId': ?brandId,
        'receiverStatus': ?receiverStatus,
        'page': page,
        'pageSize': pageSize,
      },
    ),
    StockOverviewRow.fromJson,
  );

  /// Sends what is parked for this transfer. False while there is no signal.
  Future<bool> drainTransfer(String id) => _api.drain('$_transfers/$id/');

  /// Absolute quantities, 1-500 products. [step] is the status the numbers
  /// were typed under: the server refuses them (`transfer_step_finished`) once
  /// that step is over, so a late save never lands in the wrong column.
  Future<void> saveTransferLines(
    String id,
    TransferStatus step,
    Map<String, int?> lines, {
    required String label,
  }) async {
    final path = '$_transfers/$id/lines';
    final body = {
      'status': step.name,
      'lines': [
        for (final line in lines.entries)
          {'productId': line.key, 'quantity': line.value},
      ],
    };

    // Behind parked scans too: a number typed after a scan must not land
    // before it.
    if (!await drainTransfer(id)) {
      await _api.park('PUT', path, label: label, body: body);

      throw WriteQueued();
    }

    await _api.queuedWrite('PUT', path, label: label, body: body);
    await _patchCopy(id, body);
  }

  /// One scan is one unit, pack barcodes too. Answers the product's new total,
  /// or throws [WriteQueued] when the scan had to be parked.
  ///
  /// A product nobody ordered is refused with `product_not_in_transfer`; while
  /// collecting, [addNew] adds it.
  Future<({String productId, int quantity})> scanTransfer(
    String id,
    TransferStatus step,
    String code, {
    bool addNew = false,
  }) async {
    final path = '$_transfers/$id/scan';
    final body = {
      'status': step.name,
      'code': code,
      if (addNew) 'addNew': true,
    };

    // A save still waiting for a signal would overwrite this scan later, so
    // the scan has to wait behind it.
    if (await drainTransfer(id)) {
      try {
        final res = await _api.post<Map<String, dynamic>>(path, body: body);

        await _patchCopy(id, {
          'status': step.name,
          'lines': [res],
        });

        return (
          productId: '${res['productId']}',
          quantity: (res['quantity'] as num).toInt(),
        );
      } on ApiException catch (e) {
        if (e.status != 0) rethrow;
      }
    }

    await _api.park('POST', path, label: code, body: body);

    throw WriteQueued();
  }

  /// Corrects the step before the one [shown] is on, without moving on: the
  /// order while it is being collected, what was collected until it arrives.
  /// [lines] are the changed quantities only; all are saved, or none.
  ///
  /// Never queued: the other side is already working from these numbers.
  Future<TransferOrderView> editTransferStage(
    TransferOrder shown,
    Map<String, int> lines,
  ) async {
    if (!await drainTransfer(shown.id)) throw ApiException(0, 'offline');

    final path = '$_transfers/${shown.id}';
    final view = await _api.put<Map<String, dynamic>>(
      '$path/stage',
      body: {
        'status': shown.status.name,
        'seen': ?shown.seen,
        'lines': [
          for (final line in lines.entries)
            {'productId': line.key, 'quantity': line.value},
        ],
      },
    );

    _api.writeCached(path, view);

    return TransferOrderView.fromJson(view);
  }

  /// Finishes the step [shown] is on and answers where the transfer stands
  /// now. Safe to repeat, never queued: it moves stock and has to run after
  /// every save. 409 `transfer_changed` when the numbers were corrected since
  /// [shown] was read.
  Future<TransferOrderView> finishTransferStep(TransferOrder shown) async {
    final id = shown.id;
    final step = shown.status;
    final action = switch (step) {
      TransferStatus.draft => 'submit',
      TransferStatus.submitted => 'collect',
      TransferStatus.collected => 'receive',
      _ => throw StateError('nothing to finish in ${step.name}'),
    };

    final view = await _api.post<Map<String, dynamic>>(
      '$_transfers/$id/$action',
      query: {'seen': ?shown.seen},
    );

    _api.writeCached('$_transfers/$id', view);

    return TransferOrderView.fromJson(view);
  }

  Future<ExcelOutcome> transferExcel(String id, String lang) => _file(
    'GET',
    '$_transfers/$id/excel',
    query: {'language': lang},
    fallbackName: 'transfer.xlsx',
  );

  // ------------------------------------------------------------- counts

  /// Cached-then-fresh: a count sheet is opened, left, and opened again all
  /// morning, and the list of them changes about twice a day.
  Stream<List<StockCountSummary>> countsLive({
    String? locationId,
    StockCountStatus? status,
  }) => _api
      .cached<List<dynamic>>(
        _counts,
        query: {
          'locationId': ?locationId,
          if (status != null) 'status': status.name,
        },
      )
      .map(_parseCounts);

  static List<StockCountSummary> _parseCounts(List<dynamic> res) => res
      .map(
        (e) => StockCountSummary.fromJson((e as Map).cast<String, dynamic>()),
      )
      .toList();

  /// 409 `count_in_progress` when the branch already has an open sheet.
  Future<StockCountView> startCount({
    required String locationId,
    String? categoryId,
    String? note,
  }) async => StockCountView.fromJson(
    await _api.post<Map<String, dynamic>>(
      _counts,
      body: {
        'locationId': locationId,
        'categoryId': ?categoryId,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ),
  );

  Future<StockCountView> count(String id) async => StockCountView.fromJson(
    await _api.get<Map<String, dynamic>>('$_counts/$id'),
  );

  /// Absolute counted quantities, so the save means the same whenever it
  /// lands — which is what lets it wait in the offline queue.
  Future<void> saveCountLines(
    String id,
    List<StockCountLineInput> lines, {
    String? label,
  }) => _api.queuedWrite(
    'PUT',
    '$_counts/$id/lines',
    label: label ?? id,
    body: {'lines': lines.map((l) => l.toJson()).toList()},
  );

  /// A barcode (its pack quantity counts) or an SKU. The server keeps the
  /// tally, so a double scan of the same code is two units, not one.
  ///
  /// With [onlyListed], a product outside the sheet is refused with 409
  /// `product_not_in_count` and nothing is saved. Never for a parked scan: the
  /// queue drops what is refused, and the counted units with it.
  Future<StockCountScanResult> scanCount(
    String id,
    String code, {
    int quantity = 1,
    bool onlyListed = false,
  }) async => StockCountScanResult.fromJson(
    await _api.post<Map<String, dynamic>>(
      '$_counts/$id/scan',
      body: {
        'code': code,
        'quantity': quantity,
        if (onlyListed) 'onlyListed': true,
      },
    ),
  );

  /// Products matching [search] that are not on this open sheet, at most 10.
  Future<List<UnlistedProduct>> searchOutsideCount(
    String id,
    String search,
  ) async => [
    for (final product in await _api.get<List<dynamic>>(
      '$_counts/$id/outside',
      query: {'search': search},
    ))
      UnlistedProduct.fromJson((product as Map).cast<String, dynamic>()),
  ];

  /// A scan made with no signal: parked in the offline queue, where it stands
  /// for exactly the one scan it was. Throws [WriteQueued] — which is what the
  /// scanner shows as "pending" rather than as a failure.
  ///
  /// Not idempotent, deliberately: two scans of the same code are two units,
  /// so the queue sending each parked scan once is the correct arithmetic.
  Future<void> queueScan(String id, String code, {int quantity = 1}) =>
      _api.queuedWrite(
        'POST',
        '$_counts/$id/scan',
        label: code,
        body: {'code': code, 'quantity': quantity},
      );

  /// Writes the sheet into stock. `uncounted: zero` empties what nobody
  /// counted (a full count); `keep` leaves it alone. 409 `stock_changed`
  /// unless [confirmMoved] when a counted shelf has moved since.
  Future<StockCountApplyResult> applyCount(
    String id, {
    bool zeroUncounted = false,
    bool confirmMoved = false,
    List<String> skip = const [],
  }) async => StockCountApplyResult.fromJson(
    await _api.post<Map<String, dynamic>>(
      '$_counts/$id/apply',
      body: {
        'uncounted': zeroUncounted ? 'zero' : 'keep',
        if (confirmMoved) 'confirmMoved': true,
        if (skip.isNotEmpty) 'skip': skip,
      },
    ),
  );

  Future<void> deleteCount(String id) => _api.delete<void>('$_counts/$id');

  // ------------------------------------------------------- Excel export

  static const _excelTemplates = 'api/admin/excel-templates';
  static const _excelJobs = 'api/admin/excel-jobs';

  /// The column layouts one list can be written with: the backend's built-in
  /// ones plus the store's own. [lang] names the built-in ones.
  Future<List<ExcelTemplate>> excelTemplates(
    InventoryExcel entity,
    String lang,
  ) async =>
      (await _api.get<List<dynamic>>(
        _excelTemplates,
        query: {'entity': entity.name, 'lang': lang},
      ))
          .map(
            (e) => ExcelTemplate.fromJson((e as Map).cast<String, dynamic>()),
          )
          .toList();

  /// The list or document as an Excel file. [request] is the document
  /// (`documentId`) or the filters the screen is showing, plus the
  /// `templateId` to write it with.
  ///
  /// A small file comes back as bytes; a big list answers 202 with a job that
  /// prepares it, which [excelJob] follows and [excelJobFile] collects.
  Future<ExcelOutcome> exportExcel(
    InventoryExcel entity,
    Map<String, dynamic> request,
  ) => _file(
    'POST',
    'api/admin/inventory-excel/${entity.name}',
    body: request,
    fallbackName: '${entity.name}.xlsx',
  );

  Future<ExcelJob> excelJob(String id) async =>
      ExcelJob.fromJson(await _api.get<Map<String, dynamic>>('$_excelJobs/$id'));

  /// A finished job's file. The server keeps it a day.
  Future<ExcelOutcome> excelJobFile(ExcelJob job) => _file(
    'GET',
    '$_excelJobs/${job.id}/download',
    fallbackName: job.fileName,
  );

  /// A request whose answer is a file rather than JSON.
  ///
  /// Dio directly, because both the bytes and the name in
  /// `Content-Disposition` matter — and an error still arrives as JSON, in
  /// those same bytes.
  Future<ExcelOutcome> _file(
    String method,
    String path, {
    required String fallbackName,
    Object? body,
    Map<String, dynamic>? query,
  }) async {
    final Response<List<int>> res;

    try {
      res = await _api.dio.request<List<int>>(
        path,
        data: body,
        queryParameters: query,
        options: Options(method: method, responseType: ResponseType.bytes),
      );
    } on DioException catch (e) {
      throw ApiException(0, e.message ?? 'Network error');
    }

    final status = res.statusCode ?? 0;
    final bytes = res.data ?? const <int>[];
    final text = bytes.isEmpty ? null : _asJson(bytes);

    if (status < 200 || status >= 300) {
      throw ApiException(
        status,
        (text?['message'] ?? text?['error'] ?? 'Request failed ($status)')
            .toString(),
        errorCode: (text?['errorCode'] ?? text?['code'])?.toString(),
      );
    }

    // Too big to answer with: the server queued it instead.
    if (status == 202 && text != null) {
      return ExcelJobStarted(ExcelJob.fromJson(text));
    }

    return ExcelFile(
      Uint8List.fromList(bytes),
      excelFileName(res.headers.value('content-disposition'), fallbackName),
    );
  }

  /// The body as JSON, or null when it is the file itself.
  static Map<String, dynamic>? _asJson(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));

      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

}

final inventoryRepositoryProvider = Provider(
  (ref) => InventoryRepository(ref.watch(apiProvider)),
);
