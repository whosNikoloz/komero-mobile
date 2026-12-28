import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/net/api_client.dart';

/// The store-management areas beyond the catalog: discounts, the blog and the
/// FAQ. They are the parts of the web admin an operator actually adds things
/// to from a phone — the rest of that panel is configuration, which is a
/// desk job.
///
/// Promotions live on `admin/promotions` and the blog on `api/blog/*`, both on
/// the same host and the same operator token as everything else; the FAQ is on
/// the `FAQ` controller like the catalog.

// ─── Promotions ──────────────────────────────────────────────────────────────

/// Mirrors the backend's integer status. Everything the phone shows hangs off
/// this, so it is modelled rather than passed around as a bare int.
enum PromotionStatus {
  draft(1),
  scheduled(2),
  active(3),
  paused(4),
  expired(5),
  exhausted(6),
  archived(7);

  const PromotionStatus(this.wire);

  final int wire;

  static PromotionStatus from(Object? value) {
    final n = value is int ? value : int.tryParse('$value');

    for (final s in PromotionStatus.values) {
      if (s.wire == n) return s;
    }

    return PromotionStatus.draft;
  }

  /// A live promotion can be paused and a paused one resumed; the rest are
  /// end states the phone does not try to move.
  bool get canPause => this == PromotionStatus.active;
  bool get canResume => this == PromotionStatus.paused || this == PromotionStatus.draft;
}

class Promotion {
  Promotion({
    required this.id,
    required this.name,
    required this.status,
    required this.isLiveNow,
    required this.summary,
    required this.redemptionCount,
    required this.couponCount,
    required this.isCoupon,
  });

  factory Promotion.fromJson(Map j) => Promotion(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        status: PromotionStatus.from(j['status']),
        isLiveNow: j['isLiveNow'] == true,
        summary: '${j['summary'] ?? j['description'] ?? ''}',
        redemptionCount: (j['redemptionCount'] as num?)?.toInt() ?? 0,
        couponCount: (j['couponCount'] as num?)?.toInt() ?? 0,
        // 2 is Coupon, 1 is Automatic.
        isCoupon: '${j['activationType']}' == '2',
      );

  final String id;
  final String name;
  final PromotionStatus status;
  final bool isLiveNow;
  final String summary;
  final int redemptionCount;
  final int couponCount;
  final bool isCoupon;
}

/// How much comes off. The admin panel offers six benefit types with their own
/// field sets; the phone creates the two that cover almost every discount an
/// operator types in on the move, and the web panel keeps the rest.
enum DiscountKind { percent, amount }

class PromotionRepository {
  PromotionRepository(this._api);

  final KomeroApi _api;

  Stream<List<Promotion>> listLive() => _api
      .cached<Map<String, dynamic>>(
        'admin/promotions',
        query: {'page': 1, 'pageSize': 100},
      )
      .map((res) => [
            for (final e in res['items'] as List? ?? const [])
              Promotion.fromJson(e as Map),
          ]);

  /// Creates the straightforward case: a percentage or amount off the whole
  /// order, either automatic or behind one coupon code.
  Future<String> create({
    required String name,
    required DiscountKind kind,
    required num value,
    String? couponCode,
    DateTime? endsAt,
  }) async {
    final res = await _api.post<Map<String, dynamic>>('admin/promotions', body: {
      'name': name,
      'activationType': couponCode == null || couponCode.isEmpty ? 1 : 2,
      'combinability': 1, // Exclusive — the safe default for a quick discount.
      'benefit': {
        'type': kind == DiscountKind.percent ? 'PercentOff' : 'AmountOff',
        if (kind == DiscountKind.percent) 'percent': value else 'amount': value,
        'appliesToOrder': true,
      },
      'targets': [
        {'targetType': 1, 'targetId': null, 'isExclusion': false},
      ],
      'endAtLocal': endsAt?.toIso8601String(),
    });

    final id = '${res['id'] ?? ''}';

    if (id.isNotEmpty && couponCode != null && couponCode.isNotEmpty) {
      await _api.post<dynamic>('admin/promotions/$id/coupons', body: {
        'code': couponCode,
      });
    }

    return id;
  }

  Future<void> activate(String id) =>
      _api.post<dynamic>('admin/promotions/$id/activate');

  Future<void> pause(String id) => _api.post<dynamic>('admin/promotions/$id/pause');

  /// Archive, not erase — the backend keeps redemption history.
  Future<void> archive(String id) => _api.delete<dynamic>('admin/promotions/$id');
}

final promotionRepositoryProvider =
    Provider((ref) => PromotionRepository(ref.watch(apiProvider)));

// ─── Blog ────────────────────────────────────────────────────────────────────

enum BlogStatus { draft, published, archived }

class BlogPost {
  BlogPost({
    required this.id,
    required this.title,
    required this.excerpt,
    required this.status,
    this.coverImage,
    this.publishedAt,
    this.categories = const [],
    this.tags = const [],
    this.raw = const {},
  });

  factory BlogPost.fromJson(Map j) {
    final status = '${j['status'] ?? ''}'.toLowerCase();

    return BlogPost(
      id: '${j['id'] ?? ''}',
      title: '${j['title'] ?? ''}',
      excerpt: '${j['excerpt'] ?? ''}',
      status: BlogStatus.values.firstWhere(
        (s) => s.name == status || '${s.index}' == status,
        orElse: () => j['isPublished'] == true || j['publishedAt'] != null
            ? BlogStatus.published
            : BlogStatus.draft,
      ),
      coverImage: j['coverImage'] as String?,
      publishedAt: DateTime.tryParse('${j['publishedAt'] ?? ''}'),
      categories: _terms(j['categories']),
      tags: _terms(j['tags']),
      raw: j.cast<String, dynamic>(),
    );
  }

  static List<BlogTerm> _terms(Object? list) => [
        for (final t in (list as List?) ?? const []) BlogTerm.fromJson(t as Map),
      ];

  final String id;
  final String title;
  final String excerpt;
  final BlogStatus status;
  final String? coverImage;
  final DateTime? publishedAt;
  final List<BlogTerm> categories;
  final List<BlogTerm> tags;

  /// The record as the API sent it. Only a post read by id has its text here.
  final Map<String, dynamic> raw;

  bool get isPublished => status == BlogStatus.published;
}

/// A category or a tag.
class BlogTerm {
  const BlogTerm({required this.id, required this.name});

  factory BlogTerm.fromJson(Map j) =>
      BlogTerm(id: '${j['id'] ?? ''}', name: '${j['name'] ?? ''}');

  final String id;
  final String name;
}

class BlogRepository {
  BlogRepository(this._api);

  final KomeroApi _api;

  /// The admin's list, drafts and archive included; the public one has only
  /// what is published.
  ///
  /// ponytail: the first hundred, newest first. Page it when a store writes
  /// more; until then search finds the rest.
  Future<List<BlogPost>> posts({String search = '', BlogStatus? status}) async {
    final res = await _api.get<dynamic>('api/blog/admin/posts', query: {
      'page': 1,
      'pageSize': 100,
      if (search.isNotEmpty) 'search': search,
      if (status != null)
        'status': '${status.name[0].toUpperCase()}${status.name.substring(1)}',
    });

    final items = res is List ? res : (res['items'] ?? res['data'] ?? const []);

    return (items as List).map((e) => BlogPost.fromJson(e as Map)).toList();
  }

  /// One post with its text, whatever its status.
  Future<BlogPost> post(String id) async => BlogPost.fromJson(
        await _api.get<Map<String, dynamic>>('api/blog/admin/posts/$id'),
      );

  /// Posts are created as drafts and published separately, which is why the
  /// phone can write one on the way somewhere and publish it later.
  Future<String> createPost(Map<String, dynamic> body) async {
    final res =
        await _api.post<Map<String, dynamic>>('api/blog/posts', body: body);

    return '${res['id'] ?? ''}';
  }

  /// Replaces the whole record: a field left out is a field emptied.
  Future<void> updatePost(String id, Map<String, dynamic> body) =>
      _api.put<void>('api/blog/posts/$id', body: body);

  /// Puts the picture on the post as its cover.
  Future<void> uploadCover(String postId, MultipartFile file) {
    final form = FormData()
      ..fields.add(MapEntry('id', postId))
      ..files.add(MapEntry('files', file));

    return _api.post<dynamic>('api/blog/images', body: form);
  }

  Future<void> publish(String id) =>
      _api.post<dynamic>('api/blog/posts/$id/publish');

  Future<void> archive(String id) =>
      _api.post<dynamic>('api/blog/posts/$id/archive');

  Future<void> deletePost(String id) => _api.delete<void>('api/blog/posts/$id');

  Future<List<BlogTerm>> categories() => _termList('api/blog/categories');

  Future<List<BlogTerm>> tags() => _termList('api/blog/tags');

  Future<List<BlogTerm>> _termList(String path) async => [
        for (final t in await _api.get<List<dynamic>>(path))
          BlogTerm.fromJson(t as Map),
      ];

  Future<String> createCategory(String name, {required int order}) =>
      _createTerm('api/blog/categories', {
        'name': name,
        'displayOrder': order,
        'isActive': true,
      });

  Future<String> createTag(String name) =>
      _createTerm('api/blog/tags', {'name': name});

  Future<String> _createTerm(String path, Map<String, dynamic> body) async =>
      '${(await _api.post<Map<String, dynamic>>(path, body: body))['id']}';
}

final blogRepositoryProvider =
    Provider((ref) => BlogRepository(ref.watch(apiProvider)));

// ─── FAQ ─────────────────────────────────────────────────────────────────────

class Faq {
  Faq({required this.id, required this.question, required this.answer});

  factory Faq.fromJson(Map j) => Faq(
        id: '${j['id'] ?? ''}',
        question: '${j['question'] ?? ''}',
        answer: '${j['answer'] ?? ''}',
      );

  final String id;
  final String question;
  final String answer;
}

class FaqRepository {
  FaqRepository(this._api);

  final KomeroApi _api;

  Future<List<Faq>> list() async {
    final res = await _api.get<List<dynamic>>('FAQ/get-all-faqs');

    return res.map((e) => Faq.fromJson(e as Map)).toList();
  }

  Future<void> save({
    String? id,
    required String question,
    required String answer,
  }) {
    // The create endpoint wants the display flags too; they are not worth a
    // control on the phone, so a FAQ written here is live and unpinned.
    final body = {
      'id': ?id,
      'question': question,
      'answer': answer,
      'isActive': true,
      'isFeatured': false,
      'orderNum': 0,
    };

    return id == null
        ? _api.post<dynamic>('FAQ/add-faq', body: body)
        : _api.put<void>('FAQ/update-faq', body: body);
  }

  Future<void> delete(String id) => _api.delete<void>('FAQ/delete-faq-by-$id');
}

final faqRepositoryProvider =
    Provider((ref) => FaqRepository(ref.watch(apiProvider)));

// ─── Customers ───────────────────────────────────────────────────────────────

/// `GET api/Customer` — one shopper as the list and the detail both show them.
/// Operator-only: this is personal data, and the backend gates it on
/// `customers.manage`.
class Customer {
  Customer({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.ordersCount,
    required this.totalSpent,
    required this.status,
    this.joinDate,
  });

  factory Customer.fromJson(Map j) => Customer(
        id: '${j['id'] ?? ''}',
        firstName: '${j['firstName'] ?? ''}'.trim(),
        lastName: '${j['lastName'] ?? ''}'.trim(),
        email: '${j['email'] ?? ''}'.trim(),
        phone: '${j['phone'] ?? ''}'.trim(),
        ordersCount: (j['ordersCount'] ?? 0) as num,
        totalSpent: (j['totalSpent'] ?? 0) as num,
        status: '${j['status'] ?? ''}',
        joinDate: DateTime.tryParse('${j['joinDate']}'),
      );

  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final num ordersCount;
  final num totalSpent;
  final String status;
  final DateTime? joinDate;

  /// Falls back to the e-mail: a guest checkout leaves the name empty, and a
  /// blank row is worse than an address.
  String get name {
    final full = '$firstName $lastName'.trim();

    return full.isEmpty ? (email.isEmpty ? id : email) : full;
  }
}

class CustomerRepository {
  CustomerRepository(this._api);

  final KomeroApi _api;

  /// The list is paged server-side and carries no search parameter, so the
  /// screen filters the page it has rather than asking for a query the API
  /// does not take.
  Future<({List<Customer> items, int total, bool hasMore})> list({
    int page = 1,
    int pageSize = 30,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      'api/Customer',
      query: {'page': page, 'pageSize': pageSize},
    );

    return (
      items: ((res['items'] ?? const []) as List)
          .map((e) => Customer.fromJson(e as Map))
          .toList(),
      total: (res['totalCount'] ?? 0) as int,
      hasMore: res['hasNextPage'] == true,
    );
  }
}

final customerRepositoryProvider =
    Provider((ref) => CustomerRepository(ref.watch(apiProvider)));

// ─── Operators (staff and permissions) ───────────────────────────────────────

/// A permission template, made on the web (Users → Permissions). The app only
/// gives one to an operator.
typedef PermissionTemplate = ({String id, String name});

/// `GET User/operators` — who else can sign in to this store.
class Operator {
  Operator({
    required this.userId,
    required this.email,
    required this.username,
    required this.isActive,
    required this.role,
    this.templateId,
    this.templateName,
  });

  factory Operator.fromJson(Map j) => Operator(
        userId: '${j['userId'] ?? ''}',
        email: '${j['email'] ?? ''}',
        username: (j['username'] as String?)?.trim(),
        isActive: j['isActive'] != false,
        role: '${j['role'] ?? 'Member'}',
        templateId: j['permissionTemplateId'] as String?,
        templateName: j['permissionTemplateName'] as String?,
      );

  final String userId;
  final String email;
  final String? username;
  final bool isActive;

  /// `Owner` or `Member`.
  final String role;

  /// Null = full access.
  final String? templateId;
  final String? templateName;

  bool get isOwner => role == 'Owner';

  String get displayName =>
      (username?.isNotEmpty ?? false) ? username! : email;
}

class OperatorRepository {
  OperatorRepository(this._api);

  final KomeroApi _api;

  Future<List<Operator>> list() async {
    final res = await _api.get<List<dynamic>>('User/operators');

    return res.map((e) => Operator.fromJson(e as Map)).toList();
  }

  Future<List<PermissionTemplate>> templates() async {
    final res = await _api.get<List<dynamic>>('User/permission-templates');

    return [
      for (final t in res.cast<Map>())
        (id: '${t['id']}', name: '${t['name'] ?? ''}'),
    ];
  }

  /// A null [templateId] on a member is full access, said out loud: the API
  /// refuses a member with neither.
  static Map<String, dynamic> _access(bool asOwner, String? templateId) => {
        'asOwner': asOwner,
        'permissionTemplateId': asOwner ? null : templateId,
        'fullAccess': !asOwner && templateId == null,
      };

  Future<void> add({
    required String email,
    required String password,
    String? username,
    required bool asOwner,
    required String? templateId,
  }) =>
      _api.post<dynamic>(
        'User/operators',
        body: {
          'email': email,
          'password': password,
          'username': ?username,
          ..._access(asOwner, templateId),
        },
      );

  Future<void> setAccess({
    required String userId,
    required bool asOwner,
    required String? templateId,
  }) =>
      _api.put<dynamic>(
        'User/operators/$userId/role',
        body: _access(asOwner, templateId),
      );

  Future<void> setActive({required String userId, required bool isActive}) =>
      _api.put<dynamic>(
        'User/operators/$userId/active',
        query: {'isActive': isActive},
      );

  Future<void> remove(String userId) =>
      _api.delete<dynamic>('User/operators/$userId');
}

final operatorRepositoryProvider =
    Provider((ref) => OperatorRepository(ref.watch(apiProvider)));

// ─── Delivery zones and rates ────────────────────────────────────────────────

/// How a rule turns an order into a delivery cost.
enum ShippingMethod {
  flat(0),
  weight(1),
  orderValue(2),
  distance(3);

  const ShippingMethod(this.wire);

  final int wire;

  static ShippingMethod from(Object? value) {
    final n = value is int ? value : int.tryParse('$value');

    for (final m in ShippingMethod.values) {
      if (m.wire == n) return m;
    }

    return ShippingMethod.flat;
  }
}

/// One priced rule inside a zone. The phone edits the three numbers a shop
/// actually changes — the base rate, free-delivery threshold and whether the
/// rule is on — and leaves the weight and distance maths to the web.
class ShippingRule {
  ShippingRule({
    required this.id,
    required this.zoneId,
    required this.name,
    required this.method,
    required this.baseRate,
    required this.currency,
    required this.isActive,
    this.ratePerKg,
    this.freeShippingThreshold,
    this.ratePerKm,
    this.minOrderValue,
    this.maxOrderValue,
    this.maxWeightKg,
    this.estimatedDeliveryDays,
    required this.priority,
  });

  factory ShippingRule.fromJson(Map j) => ShippingRule(
        id: '${j['id'] ?? ''}',
        zoneId: '${j['shippingZoneId'] ?? ''}',
        name: '${j['name'] ?? ''}',
        method: ShippingMethod.from(j['calculationMethod']),
        baseRate: (j['baseRate'] ?? 0) as num,
        currency: '${j['currency'] ?? 'GEL'}',
        isActive: j['isActive'] != false,
        ratePerKg: j['ratePerKg'] as num?,
        freeShippingThreshold: j['freeShippingThreshold'] as num?,
        ratePerKm: j['ratePerKm'] as num?,
        minOrderValue: j['minOrderValue'] as num?,
        maxOrderValue: j['maxOrderValue'] as num?,
        maxWeightKg: j['maxWeightKg'] as num?,
        estimatedDeliveryDays: j['estimatedDeliveryDays'] as num?,
        priority: (j['priority'] ?? 0) as num,
      );

  final String id;
  final String zoneId;
  final String name;
  final ShippingMethod method;
  final num baseRate;
  final String currency;
  final bool isActive;
  final num? ratePerKg;
  final num? freeShippingThreshold;
  final num? ratePerKm;
  final num? minOrderValue;
  final num? maxOrderValue;
  final num? maxWeightKg;
  final num? estimatedDeliveryDays;
  final num priority;

  /// `PUT Shipping/rules/{id}` replaces the rule, so an edit has to send
  /// everything back, not just the fields the phone touched.
  Map<String, dynamic> toJson({
    num? baseRate,
    num? freeShippingThreshold,
    bool? isActive,
  }) =>
      {
        'shippingZoneId': zoneId,
        'name': name,
        'calculationMethod': method.wire,
        'baseRate': baseRate ?? this.baseRate,
        'ratePerKg': ratePerKg,
        'freeShippingThreshold':
            freeShippingThreshold ?? this.freeShippingThreshold,
        'ratePerKm': ratePerKm,
        'minOrderValue': minOrderValue,
        'maxOrderValue': maxOrderValue,
        'maxWeightKg': maxWeightKg,
        'currency': currency,
        'estimatedDeliveryDays': estimatedDeliveryDays,
        'priority': priority,
        'isActive': isActive ?? this.isActive,
      };
}

/// `GET Shipping/zones` — where the store delivers, with its rates.
class ShippingZone {
  ShippingZone({
    required this.id,
    required this.name,
    required this.cities,
    required this.isActive,
    required this.isException,
    required this.sortOrder,
    required this.rules,
    this.description,
    this.districts,
    required this.countryCode,
  });

  factory ShippingZone.fromJson(Map j) => ShippingZone(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        cities: '${j['cities'] ?? ''}',
        isActive: j['isActive'] != false,
        isException: j['isException'] == true,
        sortOrder: (j['sortOrder'] ?? 0) as num,
        description: (j['description'] as String?)?.trim(),
        districts: (j['districts'] as String?)?.trim(),
        countryCode: '${j['countryCode'] ?? 'GE'}',
        rules: ((j['rules'] ?? const []) as List)
            .map((e) => ShippingRule.fromJson(e as Map))
            .toList(),
      );

  final String id;
  final String name;
  final String cities;
  final bool isActive;
  final bool isException;
  final num sortOrder;
  final String? description;
  final String? districts;
  final String countryCode;
  final List<ShippingRule> rules;

  /// What a delivery to this zone costs before any free-delivery threshold:
  /// the cheapest active rule, which is what a shopper would be quoted.
  num? get fromRate {
    final active = rules.where((r) => r.isActive).map((r) => r.baseRate);

    return active.isEmpty ? null : active.reduce((a, b) => a < b ? a : b);
  }

  /// `PUT Shipping/zones/{id}` replaces the zone the same way rules do.
  Map<String, dynamic> toJson({bool? isActive}) => {
        'name': name,
        'description': description,
        'cities': cities,
        'districts': districts,
        'countryCode': countryCode,
        'sortOrder': sortOrder,
        'isException': isException,
        'isActive': isActive ?? this.isActive,
      };
}

class ShippingRepository {
  ShippingRepository(this._api);

  final KomeroApi _api;

  Future<List<ShippingZone>> zones() async {
    final res = await _api.get<List<dynamic>>(
      'Shipping/zones',
      query: {'activeOnly': false},
    );

    return (res.map((e) => ShippingZone.fromJson(e as Map)).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)));
  }

  Future<void> setZoneActive({
    required ShippingZone zone,
    required bool isActive,
  }) =>
      _api.put<dynamic>(
        'Shipping/zones/${zone.id}',
        body: zone.toJson(isActive: isActive),
      );

  Future<void> saveRule({
    required ShippingRule rule,
    num? baseRate,
    num? freeShippingThreshold,
    bool? isActive,
  }) =>
      _api.put<dynamic>(
        'Shipping/rules/${rule.id}',
        body: rule.toJson(
          baseRate: baseRate,
          freeShippingThreshold: freeShippingThreshold,
          isActive: isActive,
        ),
      );
}

final shippingRepositoryProvider =
    Provider((ref) => ShippingRepository(ref.watch(apiProvider)));

// ─── Integrations (payment and delivery providers) ───────────────────────────

/// `GET api/Integration/statuses` — one connected service: a payment gateway,
/// a courier, an ERP. The phone reports and switches these; the credentials
/// behind them are typed on the web, where a long secret can be pasted.
class IntegrationStatus {
  IntegrationStatus({
    required this.integrationType,
    required this.code,
    required this.name,
    required this.category,
    required this.isEnabled,
    required this.isPrimary,
  });

  /// [meta] is this type's entry in `api/Integration/metadata`. The statuses
  /// themselves carry only numbers for the type and the category, so without
  /// it there is no name to show.
  factory IntegrationStatus.fromJson(Map j, [Map? meta]) => IntegrationStatus(
        integrationType: (j['integrationType'] ?? 0) as int,
        code: '${meta?['name'] ?? j['integrationTypeName'] ?? ''}',
        name: '${meta?['displayName'] ?? j['integrationTypeName'] ?? ''}',
        category: '${meta?['categoryName'] ?? j['category'] ?? ''}',
        isEnabled: j['isEnabled'] == true,
        isPrimary: j['isPrimary'] == true,
      );

  final int integrationType;

  /// `BOG`, `GoogleOAuth` — the backend's stable name, which the logo is
  /// filed under.
  final String code;
  final String name;

  /// `Payment`, `Shipping`, `Accounting`… as the backend words it.
  final String category;
  final bool isEnabled;
  final bool isPrimary;
}

class IntegrationRepository {
  IntegrationRepository(this._api);

  final KomeroApi _api;

  Future<List<IntegrationStatus>> statuses() async {
    // Started first so the two run side by side; it never throws.
    final names = _types();
    final res = await _api.get<Map<String, dynamic>>(
      'api/Integration/statuses',
    );
    final types = await names;

    return ((res['integrations'] ?? const []) as List)
        .cast<Map>()
        .map((e) => IntegrationStatus.fromJson(e, types[e['integrationType']]))
        .toList();
  }

  /// Every integration type by its number. A failure only costs the names, so
  /// the list still opens without it.
  Future<Map<Object?, Map>> _types() async {
    try {
      final res = await _api.cachedOnce<Map<String, dynamic>>(
        'api/Integration/metadata',
      );

      return {
        for (final t in ((res['integrationTypes'] ?? const []) as List)
            .cast<Map>())
          t['value']: t,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Switching one off stops the storefront offering it. Switching it back on
  /// is a web job: enabling takes the configuration with it, and that means
  /// pasting keys.
  Future<void> disable(int integrationType) => _api.post<dynamic>(
        'api/Integration/disable',
        body: {'integrationType': integrationType},
      );

  /// Asks the backend to call the provider. Answers whatever the provider
  /// said, so the message is shown as it comes.
  Future<({bool ok, String message})> test(int integrationType) async {
    final res = await _api.post<Map<String, dynamic>>(
      'api/Integration/test/$integrationType',
    );

    // The backend answers `success: false` on a refusal and leaves the field
    // out when it worked, so only an explicit false is a failure.
    return (
      ok: res['success'] != false,
      message: '${res['message'] ?? ''}',
    );
  }
}

final integrationRepositoryProvider =
    Provider((ref) => IntegrationRepository(ref.watch(apiProvider)));

// ─── Store languages ─────────────────────────────────────────────────────────

/// One language the storefront is published in. The phone never adds or
/// removes them — that is a desk job — it only needs to know which ones a
/// translatable field has to offer.
class StoreLanguage {
  StoreLanguage({
    required this.code,
    required this.name,
    required this.isDefault,
  });

  factory StoreLanguage.fromJson(Map j) => StoreLanguage(
        code: '${j['code'] ?? ''}',
        name: '${j['name'] ?? j['code'] ?? ''}',
        isDefault: j['isDefault'] == true,
      );

  final String code;
  final String name;
  final bool isDefault;
}

class LanguageRepository {
  LanguageRepository(this._api);

  final KomeroApi _api;

  Future<List<StoreLanguage>> active() async {
    final res = await _api.get<List<dynamic>>('Language/get-active-languages');

    return res
        .map((e) => StoreLanguage.fromJson(e as Map))
        .where((lang) => lang.code.isNotEmpty)
        .toList();
  }

  /// Cached-then-fresh: every translatable field opens on this list, and it
  /// is the same list all day.
  Stream<List<StoreLanguage>> activeLive() =>
      _api.cached<List<dynamic>>('Language/get-active-languages').map(
            (res) => res
                .map((e) => StoreLanguage.fromJson(e as Map))
                .where((lang) => lang.code.isNotEmpty)
                .toList(),
          );
}

final languageRepositoryProvider =
    Provider((ref) => LanguageRepository(ref.watch(apiProvider)));

/// The store's published languages, for every translation editor.
final storeLanguagesProvider = StreamProvider(
  (ref) => ref.watch(languageRepositoryProvider).activeLive(),
);
