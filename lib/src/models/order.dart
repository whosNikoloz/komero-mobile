/// Mirrors `DomainLayer.Common.Enums.OrderStatus` — integer on the wire.
enum OrderStatus {
  pending(0),
  paid(1),
  processing(2),
  shipped(3),
  delivered(4),
  cancelled(5),
  refunded(6);

  const OrderStatus(this.wire);

  final int wire;

  /// The wire carries either the integer or the C# enum's name — the order
  /// list and the live event stream disagree about which, and the web admin
  /// normalises both (`normalizeStatus` in `commerce/components/admin/order/
  /// orders-table.tsx`). Parsing only the integer is why every order read as
  /// pending: `int.tryParse('Delivered')` is null, and null matched nothing.
  static OrderStatus fromWire(Object? v) {
    if (v is OrderStatus) return v;

    final i = v is int ? v : int.tryParse('$v');

    if (i != null) {
      return OrderStatus.values.firstWhere(
        (s) => s.wire == i,
        orElse: () => OrderStatus.pending,
      );
    }

    final name = '$v'.trim().toLowerCase();

    return OrderStatus.values.firstWhere(
      (s) => s.name.toLowerCase() == name,
      orElse: () => OrderStatus.pending,
    );
  }
}

/// Which sales channel the order came from.
enum OrderChannel {
  webShop(1),
  b2b(2),

  /// Recorded at a Komero POS till — its status changes only via till returns,
  /// so the app never offers status edits on these.
  pos(3);

  const OrderChannel(this.wire);

  final int wire;

  /// Integer or enum name, for the same reason as [OrderStatus.fromWire].
  static OrderChannel? fromWire(Object? v) {
    if (v == null) return null;

    if (v is OrderChannel) return v;

    final i = v is int ? v : int.tryParse('$v');

    if (i != null) {
      for (final c in OrderChannel.values) {
        if (c.wire == i) return c;
      }

      return null;
    }

    final name = '$v'.trim().toLowerCase();

    for (final c in OrderChannel.values) {
      if (c.name.toLowerCase() == name) return c;
    }

    return null;
  }
}

class OrderSummary {
  OrderSummary({
    required this.id,
    required this.date,
    required this.status,
    required this.items,
    required this.total,
    this.subtotal = 0,
    this.tax = 0,
    this.shippingCost = 0,
    this.discount = 0,
    this.channel,
    this.customerName,
    this.coverImage,
    this.isGuestOrder = false,
    this.hasPreOrder = false,
    this.isCompany = false,
  });

  final String id;
  final DateTime? date;
  final OrderStatus status;
  final int items;
  final num total;
  final num subtotal;
  final num tax;
  final num shippingCost;
  final num discount;
  final OrderChannel? channel;
  final String? customerName;
  final String? coverImage;
  final bool isGuestOrder;

  /// At least one line is a pre-order: the stock has to arrive before this
  /// order can ship. The web admin badges the row for the same reason.
  final bool hasPreOrder;

  /// `customerType` 1: billed to a company, not a person. The summary's
  /// `customerName` already arrives as "შპს ალფა"; the detail carries the
  /// legal form and identification code.
  final bool isCompany;

  bool get isPos => channel == OrderChannel.pos;

  factory OrderSummary.fromJson(Map<String, dynamic> j) {
    final images = j['images'] as List?;

    return OrderSummary(
      id: '${j['id']}',
      date: DateTime.tryParse('${j['date']}'),
      status: OrderStatus.fromWire(j['status']),
      // `?? 0` has to come last: the ternary used to test the defaulted value
      // and then cast the raw one, so a payload with no `items` threw.
      items: switch (j['items']) {
        final int n => n,
        final num n => n.toInt(),
        final Object? v => int.tryParse('$v') ?? 0,
      },
      total: (j['total'] ?? 0) as num,
      subtotal: (j['subtotal'] ?? 0) as num,
      tax: (j['tax'] ?? 0) as num,
      shippingCost: (j['shippingCost'] ?? 0) as num,
      discount: (j['discount'] ?? 0) as num,
      channel: OrderChannel.fromWire(j['channel']),
      customerName: j['customerName'] as String?,
      coverImage: images == null || images.isEmpty
          ? null
          // Order images are objects with `imagePath`, never bare strings.
          : '${(images.first as Map)['imagePath']}',
      isGuestOrder: j['isGuestOrder'] == true,
      hasPreOrder: j['hasPreOrder'] == true,
      isCompany: j['customerType'] == 1,
    );
  }
}

class OrderItem {
  OrderItem({
    required this.id,
    required this.name,
    required this.price,
    required this.quantity,
    this.productId,
    this.sku,
    this.image,
    this.isPreOrder = false,
  });

  final String id;
  final String name;
  final num price;
  final int quantity;
  final String? productId;
  final String? sku;
  final String? image;

  /// The backend marked this line a pre-order: it was bought at or below zero
  /// stock, under the product's "continue selling" setting, so it cannot ship
  /// until the goods arrive. Same flag the web admin badges.
  final bool isPreOrder;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        isPreOrder: j['isPreOrder'] == true,
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        price: (j['price'] ?? 0) as num,
        quantity: (j['quantity'] ?? 0) is int
            ? j['quantity'] as int
            : int.tryParse('${j['quantity']}') ?? 0,
        productId: j['productId'] as String?,
        sku: j['sku'] as String?,
        image: j['image'] as String?,
      );
}

/// A company buyer's legal form. Integer on the wire, like every other enum
/// here; the abbreviation is what the web admin prints before the name.
enum LegalForm {
  llc(1, 'შპს'),
  jsc(2, 'სს'),
  individualEntrepreneur(3, 'ი/მ');

  const LegalForm(this.wire, this.abbreviation);

  final int wire;
  final String abbreviation;

  static LegalForm? fromWire(Object? v) {
    final n = v is int ? v : int.tryParse('$v');

    for (final f in values) {
      if (f.wire == n) return f;
    }

    return null;
  }
}

class OrderCustomer {
  OrderCustomer({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phoneNumber,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String phoneNumber;

  String get fullName => '$firstName $lastName'.trim();

  factory OrderCustomer.fromJson(Map j) => OrderCustomer(
        firstName: '${j['firstName'] ?? ''}',
        lastName: '${j['lastName'] ?? ''}',
        email: '${j['email'] ?? ''}',
        phoneNumber: '${j['phoneNumber'] ?? ''}',
      );
}

/// One entry of the order's status history — the same `trackingSteps` the web
/// admin renders under "Tracking History".
class TrackingStep {
  TrackingStep({
    required this.status,
    required this.date,
    required this.completed,
    this.description,
  });

  final OrderStatus status;
  final DateTime? date;
  final bool completed;
  final String? description;

  factory TrackingStep.fromJson(Map j) => TrackingStep(
        status: OrderStatus.fromWire(j['status']),
        date: DateTime.tryParse('${j['date']}'),
        completed: j['completed'] == true,
        description: (j['description'] as String?)?.trim().isEmpty ?? true
            ? null
            : '${j['description']}'.trim(),
      );
}

class OrderDetail extends OrderSummary {
  OrderDetail({
    required super.id,
    required super.date,
    required super.status,
    required super.items,
    required super.total,
    super.subtotal,
    super.tax,
    super.shippingCost,
    super.discount,
    super.channel,
    super.customerName,
    super.coverImage,
    required this.orderItems,
    required this.shippingAddress,
    required this.currency,
    this.shippingLatitude,
    this.shippingLongitude,
    this.trackingNumber,
    this.estimatedDelivery,
    this.orderNumber,
    this.paymentStatus,
    this.paymentMethod,
    this.paymentProvider,
    this.customer,
    this.trackingSteps = const [],
    super.isCompany,
    this.legalForm,
    this.companyName,
    this.companyIdCode,
  });

  final List<OrderItem> orderItems;
  final String shippingAddress;

  /// Set when the shopper dropped a pin at checkout. Absent on orders placed
  /// with a typed address only.
  final double? shippingLatitude;
  final double? shippingLongitude;

  bool get hasPin => shippingLatitude != null && shippingLongitude != null;
  final String currency;
  final String? trackingNumber;
  final DateTime? estimatedDelivery;
  final String? orderNumber;

  /// `PartialReturned` / `Returned` read as partially refunded / refunded.
  final String? paymentStatus;
  final String? paymentMethod;
  final String? paymentProvider;
  final OrderCustomer? customer;

  /// Oldest first, as the backend sends it.
  final List<TrackingStep> trackingSteps;

  /// A company buyer's legal form, name and identification code — they
  /// replace the person's name on the customer card, the way the web admin
  /// shows it. An individual entrepreneur's code arrives masked.
  final LegalForm? legalForm;
  final String? companyName;
  final String? companyIdCode;

  /// "შპს Acme" — the abbreviation the backend writes before the name.
  String get companyLabel => [
        legalForm?.abbreviation ?? '',
        companyName ?? '',
      ].where((part) => part.isNotEmpty).join(' ');

  factory OrderDetail.fromJson(Map<String, dynamic> j) {
    final base = OrderSummary.fromJson(j);

    return OrderDetail(
      id: base.id,
      date: base.date,
      status: base.status,
      items: base.items,
      total: base.total,
      subtotal: base.subtotal,
      tax: base.tax,
      shippingCost: base.shippingCost,
      discount: base.discount,
      channel: base.channel,
      customerName: base.customerName,
      coverImage: base.coverImage,
      orderItems: ((j['orderItems'] ?? const []) as List)
          .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      shippingAddress: '${j['shippingAddress'] ?? ''}',
      currency: '${j['currency'] ?? 'GEL'}',
      shippingLatitude: (j['shippingLatitude'] as num?)?.toDouble(),
      shippingLongitude: (j['shippingLongitude'] as num?)?.toDouble(),
      trackingNumber: j['trackingNumber'] as String?,
      estimatedDelivery: DateTime.tryParse('${j['estimatedDelivery']}'),
      orderNumber: j['orderNumber'] as String?,
      paymentStatus: j['paymentStatus'] as String?,
      paymentMethod: j['paymentMethod'] as String?,
      paymentProvider: j['paymentProvider'] as String?,
      customer: j['user'] == null
          ? null
          : OrderCustomer.fromJson(j['user'] as Map),
      trackingSteps: ((j['trackingSteps'] ?? const []) as List)
          .map((e) => TrackingStep.fromJson(e as Map))
          .toList(),
      isCompany: base.isCompany,
      legalForm: LegalForm.fromWire(j['legalForm']),
      companyName: j['companyName'] as String?,
      companyIdCode: j['companyIdCode'] as String?,
    );
  }
}

class Paged<T> {
  Paged({
    required this.page,
    required this.pageSize,
    required this.total,
    required this.data,
  });

  final int page;
  final int pageSize;
  final int total;
  final List<T> data;

  bool get hasMore => page * pageSize < total;

  factory Paged.fromJson(
    Map<String, dynamic> j,
    T Function(Map<String, dynamic>) item,
  ) =>
      Paged(
        page: (j['page'] ?? 1) as int,
        pageSize: (j['pageSize'] ?? 20) as int,
        total: (j['total'] ?? 0) as int,
        // `data` is the storefront's name for the rows, `items` the
        // admin lists' (orders vs. stock movements, transfers, …).
        data: ((j['items'] ?? j['data'] ?? const []) as List)
            .map((e) => item(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Real-time order event off `GET /orders/stream` (SSE).
class OrderEvent {
  OrderEvent({
    required this.orderId,
    required this.orderNumber,
    required this.eventType,
    required this.currentStatus,
    required this.total,
    this.customerName,
  });

  final String orderId;
  final String orderNumber;

  /// `Created` | `StatusChanged` | `Cancelled` | `Paid` | `PaymentCallback`
  final String eventType;
  final OrderStatus currentStatus;
  final num total;
  final String? customerName;

  factory OrderEvent.fromJson(Map<String, dynamic> j) => OrderEvent(
        orderId: '${j['orderId']}',
        orderNumber: '${j['orderNumber'] ?? ''}',
        eventType: '${j['eventType'] ?? ''}',
        currentStatus: OrderStatus.fromWire(j['currentStatus']),
        total: (j['total'] ?? 0) as num,
        customerName: j['customerName'] as String?,
      );
}

/// `POST api/admin/orders/{id}/refund` — one order has one payment, so the
/// response's `changes` list only ever carries the one entry we read here.
///
/// A guarded write: the dry run answers a merchant-facing [summary] and a
/// [confirmToken], and only a second call carrying that token moves money.
class RefundResult {
  RefundResult({
    required this.dryRun,
    required this.summary,
    required this.provider,
    required this.currency,
    required this.paid,
    required this.alreadyRefunded,
    required this.refundAmount,
    required this.full,
    this.confirmToken,
  });

  final bool dryRun;

  /// Show as-is: the backend writes the sentence the merchant should read.
  final String summary;
  final String provider;
  final String currency;
  final num paid;
  final num alreadyRefunded;
  final num refundAmount;

  /// A full refund moves the order to Refunded; a partial one leaves it.
  final bool full;
  final String? confirmToken;

  /// The gateways a refund can be sent to from here.
  static const refundableProviders = {
    'unitedpayment',
    'bog',
    'flitt',
    'keepz',
  };

  /// Payment states that still hold money we could send back.
  static const refundablePaymentStatuses = {'succeeded', 'partialreturned'};

  /// Whether the refund is on offer for this order's payment: paid through a
  /// gateway we can refund, with money still on it. POS orders never reach
  /// here — the detail screen hides every action for them. A detail that
  /// carries no payment status is left refundable; the backend then answers
  /// `payment_not_refundable`.
  static bool canRefund({String? provider, String? paymentStatus}) {
    if (!refundableProviders.contains((provider ?? '').toLowerCase())) {
      return false;
    }

    final status = (paymentStatus ?? '').toLowerCase();

    return status.isEmpty || refundablePaymentStatuses.contains(status);
  }

  factory RefundResult.fromJson(Map<String, dynamic> j) {
    final changes = (j['changes'] ?? const []) as List;
    final change = changes.isEmpty ? null : changes.first as Map;

    return RefundResult(
      dryRun: j['dryRun'] == true,
      summary: '${j['summary'] ?? ''}',
      provider: '${change?['provider'] ?? ''}',
      currency: '${change?['currency'] ?? ''}',
      paid: (change?['paid'] ?? 0) as num,
      alreadyRefunded: (change?['alreadyRefunded'] ?? 0) as num,
      refundAmount: (change?['refundAmount'] ?? 0) as num,
      full: change?['full'] == true,
      confirmToken: j['confirmToken'] as String?,
    );
  }
}

/// The refund was sent but the gateway has not confirmed it: neither a failure
/// nor a success. Running it again later is safe — the backend first reads how
/// much the gateway has already sent back.
const kRefundUnconfirmed = 'refund_unconfirmed';
