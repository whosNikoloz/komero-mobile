/// `GET api/statistics/summary` — the four headline tiles.
class SummaryStats {
  SummaryStats({
    required this.revenue,
    required this.totalOrders,
    required this.totalCustomers,
    required this.totalProducts,
  });

  final Metric revenue;
  final Metric totalOrders;
  final Metric totalCustomers;
  final Metric totalProducts;

  factory SummaryStats.fromJson(Map<String, dynamic> j) => SummaryStats(
        revenue: Metric.fromJson(j['revenue']),
        totalOrders: Metric.fromJson(j['totalOrders']),
        totalCustomers: Metric.fromJson(j['totalCustomers']),
        totalProducts: Metric.fromJson(j['totalProducts']),
      );
}

class Metric {
  Metric({
    required this.value,
    required this.previous,
    required this.changePercentage,
  });

  final num value;
  final num previous;
  final num changePercentage;

  factory Metric.fromJson(dynamic j) {
    if (j is! Map) return Metric(value: 0, previous: 0, changePercentage: 0);

    return Metric(
      value: (j['value'] ?? 0) as num,
      previous: (j['previousMonthValue'] ?? 0) as num,
      changePercentage: (j['changePercentage'] ?? 0) as num,
    );
  }
}

/// `GET api/statistics/dashboard?startDate&endDate`
class DashboardStats {
  DashboardStats({
    required this.revenue,
    required this.orders,
    required this.salesOverTime,
    required this.topSellingProducts,
    required this.inventory,
  });

  final RevenueStats revenue;
  final OrderStats orders;
  final List<SalesPoint> salesOverTime;
  final List<TopProduct> topSellingProducts;
  final InventoryStats inventory;

  /// Takings over the requested period. Summed from the daily series rather
  /// than read off `revenue.total`, which the API counts over the store's
  /// whole life — under a period header that number would be a lie.
  num get periodRevenue =>
      salesOverTime.fold<num>(0, (sum, d) => sum + d.revenue);

  num get periodOrders =>
      salesOverTime.fold<num>(0, (sum, d) => sum + d.orderCount);

  /// Average order value for the period, falling back to the API's own figure
  /// when the period has no orders to divide by.
  num get periodAverageOrderValue =>
      periodOrders == 0 ? revenue.averageOrderValue : periodRevenue / periodOrders;

  factory DashboardStats.fromJson(Map<String, dynamic> j) => DashboardStats(
        revenue: RevenueStats.fromJson(j['revenue'] ?? const {}),
        orders: OrderStats.fromJson(j['orders'] ?? const {}),
        salesOverTime: ((j['salesOverTime'] ?? const []) as List)
            .map((e) => SalesPoint.fromJson(e as Map))
            .toList(),
        topSellingProducts: ((j['topSellingProducts'] ?? const []) as List)
            .map((e) => TopProduct.fromJson(e as Map))
            .toList(),
        inventory: InventoryStats.fromJson(j['inventory'] ?? const {}),
      );
}

class RevenueStats {
  RevenueStats({
    required this.total,
    required this.today,
    required this.thisWeek,
    required this.thisMonth,
    required this.averageOrderValue,
  });

  final num total;
  final num today;
  final num thisWeek;
  final num thisMonth;
  final num averageOrderValue;

  factory RevenueStats.fromJson(Map j) => RevenueStats(
        total: (j['totalRevenue'] ?? 0) as num,
        today: (j['revenueToday'] ?? 0) as num,
        thisWeek: (j['revenueThisWeek'] ?? 0) as num,
        thisMonth: (j['revenueThisMonth'] ?? 0) as num,
        averageOrderValue: (j['averageOrderValue'] ?? 0) as num,
      );
}

class OrderStats {
  OrderStats({
    required this.total,
    required this.today,
    required this.thisWeek,
    required this.thisMonth,
    required this.statusBreakdown,
  });

  final num total;
  final num today;
  final num thisWeek;
  final num thisMonth;
  final List<StatusCount> statusBreakdown;

  factory OrderStats.fromJson(Map j) => OrderStats(
        total: (j['totalOrders'] ?? 0) as num,
        today: (j['ordersToday'] ?? 0) as num,
        thisWeek: (j['ordersThisWeek'] ?? 0) as num,
        thisMonth: (j['ordersThisMonth'] ?? 0) as num,
        statusBreakdown: ((j['statusBreakdown'] ?? const []) as List)
            .map((e) => StatusCount.fromJson(e as Map))
            .toList(),
      );
}

class StatusCount {
  StatusCount({
    required this.status,
    required this.count,
    required this.percentage,
  });

  final String status;
  final num count;
  final num percentage;

  factory StatusCount.fromJson(Map j) => StatusCount(
        status: '${j['status'] ?? ''}',
        count: (j['count'] ?? 0) as num,
        percentage: (j['percentage'] ?? 0) as num,
      );
}

class SalesPoint {
  SalesPoint({
    required this.date,
    required this.revenue,
    required this.orderCount,
  });

  final DateTime date;
  final num revenue;
  final num orderCount;

  factory SalesPoint.fromJson(Map j) => SalesPoint(
        date: DateTime.tryParse('${j['date']}') ?? DateTime.now(),
        revenue: (j['revenue'] ?? 0) as num,
        orderCount: (j['orderCount'] ?? 0) as num,
      );
}

class TopProduct {
  TopProduct({
    required this.productId,
    required this.name,
    required this.unitsSold,
    required this.revenue,
  });

  final String productId;
  final String name;
  final num unitsSold;
  final num revenue;

  factory TopProduct.fromJson(Map j) => TopProduct(
        productId: '${j['productId']}',
        name: '${j['productName'] ?? ''}',
        unitsSold: (j['totalUnitsSold'] ?? 0) as num,
        revenue: (j['totalRevenue'] ?? 0) as num,
      );
}

class InventoryStats {
  InventoryStats({required this.lowStockCount, required this.outOfStockCount});

  final num lowStockCount;
  final num outOfStockCount;

  factory InventoryStats.fromJson(Map j) => InventoryStats(
        lowStockCount: (j['lowStockCount'] ?? j['lowStockProducts'] ?? 0) as num,
        outOfStockCount:
            (j['outOfStockCount'] ?? j['outOfStockProducts'] ?? 0) as num,
      );
}

/// One day of the funnel, from `days` on the behaviour overview.
class FunnelDay {
  FunnelDay({
    required this.day,
    required this.sessions,
    required this.productViewSessions,
    required this.cartSessions,
    required this.checkoutSessions,
    required this.purchaseSessions,
  });

  final DateTime day;
  final num sessions;
  final num productViewSessions;
  final num cartSessions;
  final num checkoutSessions;
  final num purchaseSessions;

  factory FunnelDay.fromJson(Map j) => FunnelDay(
        day: DateTime.tryParse('${j['day']}') ?? DateTime.now(),
        sessions: (j['sessions'] ?? 0) as num,
        productViewSessions: (j['productViewSessions'] ?? 0) as num,
        cartSessions: (j['cartSessions'] ?? 0) as num,
        checkoutSessions: (j['checkoutSessions'] ?? 0) as num,
        purchaseSessions: (j['purchaseSessions'] ?? 0) as num,
      );
}

/// `GET api/admin/behavior/overview` — live traffic and the conversion funnel.
class BehaviorOverview {
  BehaviorOverview({
    required this.sessions,
    required this.productViewSessions,
    required this.cartSessions,
    required this.cartViewSessions,
    required this.checkoutSessions,
    required this.purchaseSessions,
    required this.activeNow,
    required this.searches,
    required this.wishlists,
    required this.contactClicks,
    required this.contactChannels,
    required this.days,
  });

  final num sessions;
  final num productViewSessions;
  final num cartSessions;
  final num cartViewSessions;
  final num checkoutSessions;
  final num purchaseSessions;

  /// Visitors on the storefront right now.
  final num activeNow;
  final num searches;
  final num wishlists;
  final num contactClicks;

  /// Contact clicks by channel: phone, whatsapp, email, viber, telegram…
  final Map<String, num> contactChannels;

  /// The funnel day by day, for the traffic trend.
  final List<FunnelDay> days;

  /// Sessions that ended in a purchase, as a percentage.
  double get conversionRate =>
      sessions == 0 ? 0 : (purchaseSessions / sessions) * 100;

  /// Carts that never reached checkout, as a percentage of carts.
  double get cartAbandonRate => cartSessions == 0
      ? 0
      : ((cartSessions - checkoutSessions) / cartSessions) * 100;

  /// Checkouts that never became an order, as a percentage of checkouts.
  double get checkoutAbandonRate => checkoutSessions == 0
      ? 0
      : ((checkoutSessions - purchaseSessions) / checkoutSessions) * 100;

  factory BehaviorOverview.fromJson(Map<String, dynamic> j) => BehaviorOverview(
        sessions: (j['sessions'] ?? 0) as num,
        productViewSessions: (j['productViewSessions'] ?? 0) as num,
        cartSessions: (j['cartSessions'] ?? 0) as num,
        cartViewSessions: (j['cartViewSessions'] ?? 0) as num,
        checkoutSessions: (j['checkoutSessions'] ?? 0) as num,
        purchaseSessions: (j['purchaseSessions'] ?? 0) as num,
        activeNow: (j['activeNow'] ?? 0) as num,
        searches: (j['searches'] ?? 0) as num,
        wishlists: (j['wishlists'] ?? 0) as num,
        contactClicks: (j['contactClicks'] ?? 0) as num,
        contactChannels: {
          for (final e in ((j['contactChannels'] ?? const {}) as Map).entries)
            '${e.key}': (e.value ?? 0) as num,
        },
        days: ((j['days'] ?? const []) as List)
            .map((e) => FunnelDay.fromJson(e as Map))
            .toList(),
      );
}

/// `GET api/admin/behavior/searches` — what shoppers typed into search.
class SearchTerm {
  SearchTerm({
    required this.term,
    required this.searches,
    required this.sessions,
    required this.zeroResultSearches,
  });

  final String term;
  final num searches;
  final num sessions;

  /// Searches that returned nothing: catalog gaps in the shopper's own words.
  final num zeroResultSearches;

  factory SearchTerm.fromJson(Map<String, dynamic> j) => SearchTerm(
        term: '${j['term'] ?? ''}',
        searches: (j['searches'] ?? 0) as num,
        sessions: (j['sessions'] ?? 0) as num,
        zeroResultSearches: (j['zeroResultSearches'] ?? 0) as num,
      );
}

/// `GET api/admin/behavior/products` — per-product interest, not just sales.
class ProductBehavior {
  ProductBehavior({
    required this.productId,
    required this.name,
    required this.image,
    required this.views,
    required this.cartAdds,
    required this.wishlists,
    required this.unitsSold,
    required this.cartRate,
    required this.purchaseRate,
  });

  final String productId;
  final String name;
  final String? image;
  final num views;
  final num cartAdds;
  final num wishlists;
  final num unitsSold;

  /// Views that turned into a cart add, and into an order, as percentages.
  final num? cartRate;
  final num? purchaseRate;

  factory ProductBehavior.fromJson(Map<String, dynamic> j) => ProductBehavior(
        productId: '${j['productId']}',
        name: '${j['name'] ?? ''}',
        image: j['image'] as String?,
        views: (j['views'] ?? 0) as num,
        cartAdds: (j['cartAdds'] ?? 0) as num,
        wishlists: (j['wishlists'] ?? 0) as num,
        unitsSold: (j['unitsSold'] ?? 0) as num,
        cartRate: j['cartRate'] as num?,
        purchaseRate: j['purchaseRate'] as num?,
      );
}

/// How a product list is ordered on `behavior/products`.
enum BehaviorSort {
  views('views'),
  cart('cart'),
  wishlists('wishlists'),
  contacts('contacts'),
  checkouts('checkouts'),
  sold('sold'),
  lowCartRate('low_cart_rate'),
  abandoned('abandoned');

  const BehaviorSort(this.wire);

  final String wire;
}

/// `GET api/admin/behavior/abandoned-checkouts` — carts that got as far as
/// checkout and stopped, with how far they got and what they were worth.
class AbandonedSession {
  AbandonedSession({
    required this.sessionId,
    required this.lastActivityAt,
    required this.stepReached,
    required this.value,
    required this.itemCount,
    required this.customerName,
    required this.maskedEmail,
  });

  final String sessionId;
  final DateTime lastActivityAt;

  /// opened | contact | shipping | payment | submitted.
  final String stepReached;
  final num value;
  final int itemCount;
  final String? customerName;
  final String? maskedEmail;

  factory AbandonedSession.fromJson(Map<String, dynamic> j) => AbandonedSession(
        sessionId: '${j['sessionId']}',
        lastActivityAt: DateTime.tryParse('${j['lastActivityAt']}')?.toLocal() ??
            DateTime.now(),
        stepReached: '${j['stepReached'] ?? ''}',
        value: (j['value'] ?? 0) as num,
        itemCount: ((j['items'] ?? const []) as List).length,
        customerName: j['customerName'] as String?,
        maskedEmail: j['maskedEmail'] as String?,
      );
}

/// `GET api/admin/behavior/sources` — channel / referrer performance.
class SourceRow {
  SourceRow({
    required this.source,
    required this.sessions,
    required this.cartSessions,
    required this.purchases,
  });

  final String source;
  final num sessions;
  final num cartSessions;
  final num purchases;

  /// Visits from this source that ordered, as a percentage.
  double get conversionRate => sessions == 0 ? 0 : (purchases / sessions) * 100;

  factory SourceRow.fromJson(Map<String, dynamic> j) => SourceRow(
        source: '${j['source'] ?? j['name'] ?? 'direct'}',
        sessions: (j['sessions'] ?? 0) as num,
        cartSessions: (j['cartSessions'] ?? 0) as num,
        purchases: (j['purchaseSessions'] ?? j['purchases'] ?? 0) as num,
      );
}

/// `GET api/admin/behavior/ai` — how much work the storefront's AI did and
/// whether the visits that used it bought more than the ones that did not.
/// The single question an operator has about the AI, with the evidence under
/// it: which features were used, what shoppers asked, and what the AI could
/// not answer.
class AiUsageReport {
  AiUsageReport({
    required this.sessions,
    required this.aiSessions,
    required this.aiCartSessions,
    required this.aiPurchaseSessions,
    required this.otherSessions,
    required this.otherPurchaseSessions,
    required this.features,
    required this.questions,
    required this.searches,
    required this.cartRecovery,
  });

  /// Every visit in the period, AI or not.
  final num sessions;

  /// Visits where the shopper actively used the AI.
  final num aiSessions;
  final num aiCartSessions;
  final num aiPurchaseSessions;
  final num otherSessions;
  final num otherPurchaseSessions;
  final List<AiFeatureUsage> features;

  /// The questions asked most, redacted and never tied to a customer.
  final List<AiQuestion> questions;

  /// Searches the AI answered with nothing — catalog gaps in the shopper's
  /// own words, as the AI saw them.
  final List<AiSearchTerm> searches;
  final AiCartRecovery cartRecovery;

  /// Share of visits that used the AI at all.
  double get aiShare => sessions == 0 ? 0 : (aiSessions / sessions) * 100;

  double get aiConversionRate =>
      aiSessions == 0 ? 0 : (aiPurchaseSessions / aiSessions) * 100;

  /// The comparison the whole tab exists for: did AI visits buy more often?
  double get otherConversionRate =>
      otherSessions == 0 ? 0 : (otherPurchaseSessions / otherSessions) * 100;

  num get failures =>
      features.fold<num>(0, (sum, f) => sum + f.failures);

  factory AiUsageReport.fromJson(Map<String, dynamic> j) => AiUsageReport(
        sessions: (j['sessions'] ?? 0) as num,
        aiSessions: (j['aiSessions'] ?? 0) as num,
        aiCartSessions: (j['aiCartSessions'] ?? 0) as num,
        aiPurchaseSessions: (j['aiPurchaseSessions'] ?? 0) as num,
        otherSessions: (j['otherSessions'] ?? 0) as num,
        otherPurchaseSessions: (j['otherPurchaseSessions'] ?? 0) as num,
        features: ((j['features'] ?? const []) as List)
            .map((e) => AiFeatureUsage.fromJson(e as Map))
            .toList(),
        questions: ((j['questions'] ?? const []) as List)
            .map((e) => AiQuestion.fromJson(e as Map))
            .toList(),
        searches: ((j['searches'] ?? const []) as List)
            .map((e) => AiSearchTerm.fromJson(e as Map))
            .toList(),
        cartRecovery: AiCartRecovery.fromJson(
          (j['cartRecovery'] ?? const {}) as Map,
        ),
      );
}

/// One AI surface: chat, search, highlights, recommendations, compare or
/// cart_recovery. The wire's own word — the screen maps it to a label.
class AiFeatureUsage {
  AiFeatureUsage({
    required this.feature,
    required this.uses,
    required this.sessions,
    required this.failures,
    required this.productClicks,
    required this.orderSessions,
  });

  final String feature;
  final num uses;
  final num sessions;
  final num failures;
  final num productClicks;

  /// Visits that ordered after first using this feature.
  final num orderSessions;

  double get conversionRate =>
      sessions == 0 ? 0 : (orderSessions / sessions) * 100;

  factory AiFeatureUsage.fromJson(Map j) => AiFeatureUsage(
        feature: '${j['feature'] ?? ''}',
        uses: (j['uses'] ?? 0) as num,
        sessions: (j['sessions'] ?? 0) as num,
        failures: (j['failures'] ?? 0) as num,
        productClicks: (j['productClicks'] ?? 0) as num,
        orderSessions: (j['orderSessions'] ?? 0) as num,
      );
}

class AiQuestion {
  AiQuestion({
    required this.text,
    required this.times,
    required this.answeredWithProducts,
  });

  final String text;
  final num times;

  /// Answers that showed a product. Short of [times], the AI was asked
  /// something the catalog did not answer.
  final num answeredWithProducts;

  factory AiQuestion.fromJson(Map j) => AiQuestion(
        text: '${j['text'] ?? ''}',
        times: (j['times'] ?? 0) as num,
        answeredWithProducts: (j['answeredWithProducts'] ?? 0) as num,
      );
}

class AiSearchTerm {
  AiSearchTerm({
    required this.term,
    required this.searches,
    required this.zeroAiHits,
  });

  final String term;
  final num searches;
  final num zeroAiHits;

  factory AiSearchTerm.fromJson(Map j) => AiSearchTerm(
        term: '${j['term'] ?? ''}',
        searches: (j['searches'] ?? 0) as num,
        zeroAiHits: (j['zeroAiHits'] ?? 0) as num,
      );
}

/// The abandoned-cart message the AI writes: shown, acted on, and how many of
/// those visits ordered.
class AiCartRecovery {
  AiCartRecovery({
    required this.shown,
    required this.continued,
    required this.dismissed,
    required this.orderSessions,
  });

  final num shown;
  final num continued;
  final num dismissed;
  final num orderSessions;

  bool get isEmpty => shown == 0 && continued == 0 && orderSessions == 0;

  factory AiCartRecovery.fromJson(Map j) => AiCartRecovery(
        shown: (j['shown'] ?? 0) as num,
        continued: (j['continued'] ?? 0) as num,
        dismissed: (j['dismissed'] ?? 0) as num,
        orderSessions: (j['orderSessions'] ?? 0) as num,
      );
}

enum AiConversationFilter {
  all('all'),
  noProducts('no_products'),
  errors('errors'),
  orders('orders');

  const AiConversationFilter(this.wire);

  final String wire;
}

/// One storefront AI chat in the list. Contact details are already taken out
/// by the server, and it is tied to no customer.
class AiConversationSummary {
  AiConversationSummary.fromJson(Map j)
    : id = '${j['conversationId'] ?? ''}',
      lastAt = DateTime.tryParse('${j['lastAt']}'),
      turns = ((j['turns'] ?? 0) as num).toInt(),
      firstQuestion = '${j['firstQuestion'] ?? ''}',
      turnsWithoutProducts = (j['turnsWithoutProducts'] ?? 0) as num,
      errors = (j['errors'] ?? 0) as num,
      orderLookups = (j['orderLookups'] ?? 0) as num,
      ordered = j['ordered'] == true;

  final String id;
  final DateTime? lastAt;
  final int turns;
  final String firstQuestion;
  final num turnsWithoutProducts;
  final num errors;

  /// Turns where the AI read the signed-in shopper's orders.
  final num orderLookups;

  /// The visit placed an order after the chat started.
  final bool ordered;
}

class AiConversation {
  AiConversation.fromJson(Map j)
    : device = j['device'] as String?,
      ordered = j['ordered'] == true,
      turns = [
        for (final t in (j['turns'] ?? const []) as List)
          AiConversationTurn.fromJson(t as Map),
      ];

  final String? device;
  final bool ordered;
  final List<AiConversationTurn> turns;
}

class AiConversationTurn {
  AiConversationTurn.fromJson(Map j)
    : at = DateTime.tryParse('${j['at']}'),
      question = '${j['question'] ?? ''}',
      answer = j['answer'] as String?,
      products = [
        for (final p in (j['products'] ?? const []) as List)
          AiConversationProduct.fromJson(p as Map),
      ],
      usedOrderTool = j['usedOrderTool'] == true,
      outcome = '${j['outcome'] ?? 'ok'}',
      latencyMs = (j['latencyMs'] ?? 0) as num;

  final DateTime? at;
  final String question;

  /// What the shopper saw; null when the call failed before any text.
  final String? answer;
  final List<AiConversationProduct> products;
  final bool usedOrderTool;

  /// `ok`, `error`, or `cancelled` when the shopper left first.
  final String outcome;
  final num latencyMs;
}

class AiConversationProduct {
  AiConversationProduct.fromJson(Map j)
    : id = '${j['productId'] ?? ''}',
      name = j['name'] as String?,
      image = j['image'] as String?;

  final String id;

  /// Null once the product is deleted.
  final String? name;
  final String? image;
}
