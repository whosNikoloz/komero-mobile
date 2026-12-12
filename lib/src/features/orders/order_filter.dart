import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../models/order.dart';

enum OrderDateRange {
  any,
  today,
  last7Days,
  last30Days,

  /// Two dates the operator picked. The bounds live on the filter itself,
  /// since an enum cannot carry them.
  custom;

  /// Oldest date an order may carry to pass this range. Null means the
  /// range does not set a floor of its own — `custom` keeps its on the
  /// filter.
  DateTime? get since {
    final now = DateTime.now();

    return switch (this) {
      OrderDateRange.any || OrderDateRange.custom => null,
      // From midnight, not from twenty-four hours ago: "today" is a day on
      // the calendar, which is what an operator counting today's orders
      // means by it.
      OrderDateRange.today => DateTime(now.year, now.month, now.day),
      OrderDateRange.last7Days => now.subtract(const Duration(days: 7)),
      OrderDateRange.last30Days => now.subtract(const Duration(days: 30)),
    };
  }
}

/// What the orders list is narrowed to.
///
/// Only `channel` is a server-side filter — `Order/get-all-orders` takes it as
/// a query parameter. Status and date have no equivalent on that endpoint, so
/// they narrow the loaded pages on the client; the sheet says so.
@immutable
class OrderFilter {
  const OrderFilter({
    this.channel,
    this.statuses = const {},
    this.dateRange = OrderDateRange.any,
    this.from,
    this.to,
    this.minTotal,
    this.maxTotal,
    this.onlyGuest = false,
    this.onlyPreOrder = false,
    this.onlyCompany = false,
  });

  final OrderChannel? channel;
  final Set<OrderStatus> statuses;
  final OrderDateRange dateRange;

  /// The bounds of [OrderDateRange.custom], inclusive of the whole `to` day.
  final DateTime? from;
  final DateTime? to;

  /// What the order came to. Client-side, like status and date.
  final num? minTotal;
  final num? maxTotal;

  /// Orders placed without an account, and orders with a line that has to
  /// arrive before the order can ship — the two that need chasing.
  final bool onlyGuest;
  final bool onlyPreOrder;

  /// Company (legal entity) orders — the ones that need an invoice made out
  /// to the company.
  final bool onlyCompany;

  int get activeCount => [
        channel != null,
        statuses.isNotEmpty,
        dateRange != OrderDateRange.any,
        minTotal != null || maxTotal != null,
        onlyGuest,
        onlyPreOrder,
        onlyCompany,
      ].where((on) => on).length;

  /// True when the channel changed, which is the only part that needs a refetch.
  bool needsRefetch(OrderFilter other) => channel != other.channel;

  bool matches(OrderSummary order) {
    if (statuses.isNotEmpty && !statuses.contains(order.status)) return false;
    if (onlyGuest && !order.isGuestOrder) return false;
    if (onlyPreOrder && !order.hasPreOrder) return false;
    if (onlyCompany && !order.isCompany) return false;
    if (minTotal != null && order.total < minTotal!) return false;
    if (maxTotal != null && order.total > maxTotal!) return false;

    final since = dateRange == OrderDateRange.custom ? from : dateRange.since;
    final until = dateRange == OrderDateRange.custom ? to : null;

    if (since != null || until != null) {
      final date = order.date;

      if (date == null) return false;
      if (since != null && date.isBefore(since)) return false;
      // The whole of the `to` day counts, not up to midnight at its start.
      if (until != null &&
          date.isAfter(DateTime(until.year, until.month, until.day, 23, 59, 59))) {
        return false;
      }
    }

    return true;
  }

  OrderFilter copyWith({
    OrderChannel? channel,
    Set<OrderStatus>? statuses,
    OrderDateRange? dateRange,
    DateTime? from,
    DateTime? to,
    num? minTotal,
    num? maxTotal,
    bool? onlyGuest,
    bool? onlyPreOrder,
    bool? onlyCompany,
    bool clearChannel = false,
    bool clearMinTotal = false,
    bool clearMaxTotal = false,
  }) =>
      OrderFilter(
        channel: clearChannel ? null : (channel ?? this.channel),
        statuses: statuses ?? this.statuses,
        dateRange: dateRange ?? this.dateRange,
        from: from ?? this.from,
        to: to ?? this.to,
        minTotal: clearMinTotal ? null : (minTotal ?? this.minTotal),
        maxTotal: clearMaxTotal ? null : (maxTotal ?? this.maxTotal),
        onlyGuest: onlyGuest ?? this.onlyGuest,
        onlyPreOrder: onlyPreOrder ?? this.onlyPreOrder,
        onlyCompany: onlyCompany ?? this.onlyCompany,
      );
}

final orderFilterProvider =
    StateProvider.autoDispose<OrderFilter>((_) => const OrderFilter());
