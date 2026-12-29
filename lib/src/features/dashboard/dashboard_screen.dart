import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/branding.dart';
import '../../data/order_stream.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/me.dart';
import '../../models/order.dart';
import '../../models/stats.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/branding.dart';
import '../../widgets/common.dart';
import '../../widgets/figures.dart';
import '../../widgets/skeleton.dart';
import '../customers/customers_screen.dart';
import '../inventory/inventory_screen.dart'
    show StockFilter, stockFilterProvider, stockListFilterProvider;
import '../orders/order_filter.dart';
import '../shell/app_shell.dart' show kNavClearance, navIndexProvider;
import 'behavior_screen.dart';
import 'sales_export.dart';
import 'stats_range.dart';
import '../auth/access.dart';
import '../../widgets/press.dart';
import '../../core/theme/app_theme.dart';

// Cached-then-fresh (see KomeroApi.cached): each of these paints the last
// answer in the first frame and replaces it when the network lands, so opening
// the app shows the shop instead of three spinners.
final meProvider = StreamProvider(
  (ref) => ref.watch(authRepositoryProvider).meLive(),
);

final summaryProvider = StreamProvider(
  (ref) => ref.watch(statsRepositoryProvider).summaryLive(),
);

final dashboardProvider = StreamProvider((ref) {
  final range = ref.watch(statsRangeProvider);

  return ref
      .watch(statsRepositoryProvider)
      .dashboardLive(from: range.from, to: range.to);
});

/// Live traffic. Polled rather than streamed: the behaviour API rebuilds today's
/// numbers when they are older than 60s, so asking more often just burns
/// battery for the same answer.
final behaviorProvider = StreamProvider((ref) async* {
  final repo = ref.watch(statsRepositoryProvider);
  final range = ref.watch(statsRangeProvider);

  while (true) {
    yield await repo.behavior(from: range.from, to: range.to);
    await Future<void>.delayed(const Duration(seconds: 60));
  }
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final me = ref.watch(meProvider);

    // A new order should move the numbers without the operator pulling down.
    ref.listen(orderEventsProvider, (_, _) {
      ref.invalidate(summaryProvider);
      ref.invalidate(dashboardProvider);
    });

    // Home sets these before the tab that reads them exists: tabs are built on
    // first opening, and an autoDispose filter nobody listens to is dropped by
    // then. Held here, they still reset with the shell on sign-out.
    ref.listen(orderFilterProvider, (_, _) {});
    ref.listen(stockFilterProvider, (_, _) {});

    return AppScaffold(
      titleWidget: StoreIdentity(fallbackTitle: l.dashboard, onDark: true),
      actions: [const OnBar(child: _LivePill()), const SizedBox(width: 12)],
      body: PullRefresh(
        onRefresh: () async {
          ref.invalidate(summaryProvider);
          ref.invalidate(dashboardProvider);
          ref.invalidate(behaviorProvider);
          await ref.read(summaryProvider.future);
        },
        child: AsyncView(
          value: me,
          onRetry: () => ref.invalidate(meProvider),
          data: (me) => me.can(Perm.analyticsView)
              ? const _DashboardBody()
              : EmptyState(
                  message: l.permissionDenied,
                  icon: LucideIcons.lock,
                ),
        ),
      ),
    );
  }
}

/// Visitors on the storefront right now, straight off the behaviour API.
class _LivePill extends ConsumerStatefulWidget {
  const _LivePill();

  @override
  ConsumerState<_LivePill> createState() => _LivePillState();
}

class _LivePillState extends ConsumerState<_LivePill>
    with SingleTickerProviderStateMixin {
  // The number refreshes once a minute, so without this the one "live" thing
  // on the screen is indistinguishable from a static badge. A slow breath, not
  // a blink: it should read as a pulse you catch, not as something demanding
  // to be looked at.
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final active = ref.allowed(Perm.behaviorView)
        ? ref.watch(behaviorProvider).value?.activeNow
        : null;

    // Someone who has asked the OS to stop animations gets a steady dot, not a
    // breathing one. It also keeps the repeat out of widget tests, where a
    // never-ending animation means pumpAndSettle never returns.
    final still = MediaQuery.disableAnimationsOf(context);

    if (still) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }

    if (active == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.success.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          FadeTransition(
            opacity: Tween(
              begin: 1.0,
              end: 0.35,
            ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: c.success,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '$active ${context.l.liveNow.toLowerCase()}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.success,
            ),
          ),
        ],
      ),
    );
  }
}

/// Home answers three questions, in this order: how is today going, what needs
/// me, and how is the period trending.
///
/// One number leads and everything else is type on the page: no panel around
/// each block, because when everything is in a box nothing stands out.
class _DashboardBody extends ConsumerWidget {
  const _DashboardBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final tag = context.localeTag;
    final summary = ref.watch(summaryProvider);
    final dashboard = ref.watch(dashboardProvider);
    final behavior = ref.allowed(Perm.behaviorView)
        ? ref.watch(behaviorProvider)
        : const AsyncValue<BehaviorOverview>.loading();

    String count(num v) => compactNumber(v, locale: tag);

    // A row leads somewhere only for who may open that place.
    final toRecentOrders = ref.allowed(Perm.ordersView)
        ? () => _openOrders(
            ref,
            const OrderFilter(dateRange: OrderDateRange.last30Days),
          )
        : null;
    final toCustomers = ref.allowed(Perm.customersView)
        ? () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const CustomersScreen()),
          )
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, kNavClearance + 16),
      children: [
        _Today(
          revenue: dashboard.value?.revenue.today,
          orders: dashboard.value?.orders.today,
          behavior: behavior.value,
          series: dashboard.value?.salesOverTime ?? const [],
        ),
        dashboard.when(
          skipLoadingOnReload: true,
          loading: () => const Padding(
            padding: EdgeInsets.only(top: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SkeletonBlock(height: 96),
                SizedBox(height: 40),
                SkeletonBlock(height: 220),
              ],
            ),
          ),
          error: (e, _) => ErrorState(
            error: e,
            onRetry: () => ref.invalidate(dashboardProvider),
          ),
          data: (d) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TaskList(stats: d),
              _Sales(stats: d),
              // The two numbers that make an operator want the whole report:
              // the share of carts and of checkouts that were walked away from.
              if (behavior.value case final b?)
                PageSection(
                  title: l.customerBehavior,
                  onOpen: () => openBehavior(context),
                  child: FigureGrid([
                    Figure(
                      label: l.cartAbandonment,
                      value: b.cartAbandonRate,
                      format: (v) => '${v.toStringAsFixed(0)}%',
                    ),
                    Figure(
                      label: l.checkoutAbandonment,
                      value: b.checkoutAbandonRate,
                      format: (v) => '${v.toStringAsFixed(0)}%',
                    ),
                    Figure(
                      label: l.searchesLabel,
                      value: b.searches,
                      format: count,
                    ),
                  ]),
                ),
              PageSection(
                title: l.last30Days,
                child: summary.when(
                  skipLoadingOnReload: true,
                  loading: () => const SkeletonBlock(height: 140),
                  error: (e, _) => ErrorState(
                    error: e,
                    onRetry: () => ref.invalidate(summaryProvider),
                  ),
                  data: (s) => Column(
                    children: [
                      _MetricRow(
                        label: l.revenue,
                        value: s.revenue.value,
                        format: _moneyTo(s.revenue.value, tag),
                        deltaPercent: s.revenue.changePercentage,
                        onTap: toRecentOrders,
                      ),
                      _MetricRow(
                        label: l.orders,
                        value: s.totalOrders.value,
                        format: count,
                        deltaPercent: s.totalOrders.changePercentage,
                        onTap: toRecentOrders,
                      ),
                      _MetricRow(
                        label: l.customers,
                        value: s.totalCustomers.value,
                        format: count,
                        deltaPercent: s.totalCustomers.changePercentage,
                        onTap: toCustomers,
                        isLast: true,
                      ),
                    ],
                  ),
                ),
              ),
              if (d.topSellingProducts.isNotEmpty)
                PageSection(
                  title: l.topProducts,
                  child: Column(
                    children: [
                      for (final (i, p) in d.topSellingProducts.take(5).indexed)
                        _TopProductRow(
                          rank: i + 1,
                          product: p,
                          isLast:
                              i == d.topSellingProducts.length.clamp(0, 5) - 1,
                        ),
                    ],
                  ),
                ),
              if (d.orders.statusBreakdown.any((s) => s.count > 0))
                PageSection(
                  title: l.ordersByStatus,
                  child: _Statuses(counts: d.orders.statusBreakdown),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Switches to the Orders tab narrowed to [filter]. Replaces whatever filter was
/// on, so the list is the one the tapped row was about.
void _openOrders(WidgetRef ref, OrderFilter filter) {
  ref.read(orderFilterProvider.notifier).state = filter;
  ref.read(navIndexProvider.notifier).state = 1;
}

/// Money on its way to [target], with the target's own digits after the point.
String Function(num) _moneyTo(num target, String tag) =>
    (v) => money(v, locale: tag, decimals: target % 1 == 0 ? 0 : 2);

/// Today in the one place an operator looks first: money taken, orders placed,
/// and the live traffic that explains both.
class _Today extends StatelessWidget {
  const _Today({
    required this.revenue,
    required this.orders,
    required this.behavior,
    required this.series,
  });

  final num? revenue;
  final num? orders;
  final BehaviorOverview? behavior;

  /// The period's daily takings. Only read to find yesterday's row, so today's
  /// figure arrives with something to be bigger or smaller than.
  final List<SalesPoint> series;

  /// Yesterday's takings, when the period on screen happens to cover them — a
  /// range that ended last week has no yesterday, and gets no comparison
  /// rather than an invented one.
  num? get _yesterday {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day - 1);

    for (final point in series) {
      if (DateUtils.isSameDay(point.date.toLocal(), day)) return point.revenue;
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;
    final before = _yesterday;
    final now = revenue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.today,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: c.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        // Bones until the figure lands, never a zero: a store that has taken
        // nothing today and one whose numbers have not arrived are different
        // facts. As tall as the figure, so nothing moves when it arrives.
        SizedBox(
          height: 64,
          child: now == null
              ? const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Shimmer(
                    child: SkeletonBar(width: 190, height: 42, radius: 10),
                  ),
                )
              : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Headline(now, format: _moneyTo(now, tag), size: 56),
                ),
        ),
        if (now != null && before != null && before > 0) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              _Delta((now - before) / before * 100, digits: 0, size: 15),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  l.vsYesterday,
                  style: TextStyle(fontSize: 15, color: c.textMuted),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 26),
        FigureGrid([
          Figure(
            label: l.orders,
            value: orders,
            format: (v) => compactNumber(v, locale: tag),
          ),
          Figure(
            label: l.sessions,
            value: behavior?.sessions,
            format: (v) => compactNumber(v, locale: tag),
          ),
          Figure(
            label: l.conversionRate,
            value: behavior?.conversionRate,
            format: (v) => '${v.toStringAsFixed(1)}%',
          ),
        ]),
      ],
    );
  }
}

/// Up or down, and by how much. The arrow carries the direction for whoever
/// cannot tell the two colours apart.
class _Delta extends StatelessWidget {
  const _Delta(this.percent, {this.digits = 1, this.size = 13});

  final num percent;
  final int digits;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = percent == 0
        ? c.textMuted
        : percent > 0
        ? c.success
        : c.error;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (percent != 0)
          Icon(
            percent > 0 ? LucideIcons.arrow_up : LucideIcons.arrow_down,
            size: size + 1,
            color: tone,
          ),
        const SizedBox(width: 2),
        Text(
          '${percent.abs().toStringAsFixed(digits)}%',
          maxLines: 1,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w600,
            fontFeatures: kTabular,
            color: tone,
          ),
        ),
      ],
    );
  }
}

/// The period's takings: the total, the line it is made of, and the switch that
/// moves both. A finger on the line turns the total into that day's.
class _Sales extends StatefulWidget {
  const _Sales({required this.stats});

  final DashboardStats stats;

  @override
  State<_Sales> createState() => _SalesState();
}

class _SalesState extends State<_Sales> {
  SalesPoint? _day;

  @override
  void didUpdateWidget(_Sales old) {
    super.didUpdateWidget(old);

    // The picked day belongs to the line that was there.
    if (old.stats != widget.stats) _day = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;
    final d = widget.stats;
    final points = d.salesOverTime;
    final total = d.periodRevenue;
    final day = _day;

    return PageSection(
      title: l.salesOverTime,
      trailing: _ExportButton(stats: d),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Kept in place under the picked day, so letting go shows the total
          // again instead of counting up to it once more.
          Stack(
            children: [
              Visibility.maintain(
                visible: day == null,
                child: Headline(total, format: _moneyTo(total, tag), size: 36),
              ),
              if (day != null)
                Text(
                  money(day.revenue, locale: tag),
                  maxLines: 1,
                  style: Headline.style(context, 36),
                ),
            ],
          ),
          Consumer(
            builder: (context, ref, _) => Text(
              day == null
                  ? ref.watch(statsRangeProvider).label(context)
                  : '${MaterialLocalizations.of(context).formatMediumDate(day.date.toLocal())}'
                        '  ·  ${l.orders}: ${day.orderCount}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: c.textMuted),
            ),
          ),
          if (points.isEmpty)
            // One line: a period without sales is not worth a screenful.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                l.noResults,
                style: TextStyle(fontSize: 15, color: c.textMuted),
              ),
            )
          else ...[
            const SizedBox(height: 16),
            TrendChart(
              days: [for (final p in points) p.date.toLocal()],
              values: [for (final p in points) p.revenue],
              onPick: (i) =>
                  setState(() => _day = i == null ? null : points[i]),
            ),
            const SizedBox(height: 16),
          ],
          const RangeChips(),
          const SizedBox(height: 8),
          _MetricRow(
            label: l.orders,
            value: d.periodOrders,
            format: (v) => compactNumber(v, locale: tag),
          ),
          _MetricRow(
            label: l.averageOrderValue,
            value: d.periodAverageOrderValue,
            format: _moneyTo(d.periodAverageOrderValue, tag),
            isLast: true,
          ),
        ],
      ),
    );
  }
}

/// Where the period's orders sit: one bar split between the statuses, and the
/// numbers under it. "How many are still to ship" is what an operator asks
/// straight after "how much did we take".
class _Statuses extends ConsumerWidget {
  const _Statuses({required this.counts});

  final List<StatusCount> counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    // Biggest pile first; they arrive in the backend's enum order.
    final ranked = counts.where((s) => s.count > 0).toList()
      ..sort((a, b) => b.count.compareTo(a.count));

    final canOpen = ref.allowed(Perm.ordersView);

    Color colour(StatusCount s) =>
        orderStatusColor(c, OrderStatus.fromWire(s.status));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Row(
            children: [
              for (final (i, s) in ranked.indexed)
                Expanded(
                  // A handful among thousands still gets a sliver.
                  flex: math.max(20, (s.percentage * 10).round()),
                  child: Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
                    child: ShareBar(1, color: colour(s), height: 10),
                  ),
                ),
            ],
          ),
        ),
        for (final (i, s) in ranked.indexed)
          _MetricRow(
            label: l.orderStatusLabel(OrderStatus.fromWire(s.status)),
            dot: colour(s),
            value: s.count,
            format: (v) => compactNumber(v, locale: context.localeTag),
            note: '${s.percentage.toStringAsFixed(0)}%',
            onTap: canOpen
                ? () => _openOrders(
                    ref,
                    OrderFilter(statuses: {OrderStatus.fromWire(s.status)}),
                  )
                : null,
            isLast: i == ranked.length - 1,
          ),
      ],
    );
  }
}

/// What needs the operator, and the way to go and do it. Each row switches tab
/// and sets the filter that shows exactly the rows it counted, so the number on
/// Home and the list it opens can never disagree.
class _TaskList extends ConsumerWidget {
  const _TaskList({required this.stats});

  final DashboardStats stats;

  /// Everything before "shipped" is still work on someone's desk. Matched on
  /// the status name because the breakdown arrives as server-side strings; an
  /// unrecognised vocabulary counts zero and the row simply stays hidden.
  static const _openStatuses = {'pending', 'paid', 'processing'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;

    // A task is a way to its tab, so it shows only to who may open that.
    final stock = ref.allowed(Perm.inventoryView);
    final out = stock ? stats.inventory.outOfStockCount.toInt() : 0;
    final low = stock ? stats.inventory.lowStockCount.toInt() : 0;

    final orders = ref.allowed(Perm.ordersView);
    final open = stats.orders.statusBreakdown
        .where((s) => orders && _openStatuses.contains(s.status.toLowerCase()))
        .fold<num>(0, (sum, s) => sum + s.count)
        .toInt();

    if (out == 0 && low == 0 && open == 0) return const SizedBox.shrink();

    void toInventory(StockFilter filter) {
      ref.read(stockFilterProvider.notifier).state = filter;
      // The count tapped is of the whole store, so the list must be too.
      ref.invalidate(stockListFilterProvider);
      ref.read(navIndexProvider.notifier).state = 2;
    }

    final tasks = [
      if (open > 0)
        (
          icon: LucideIcons.receipt_text,
          color: c.info,
          text: l.ordersToFulfil,
          count: open,
          onTap: () => _openOrders(
            ref,
            OrderFilter(statuses: _openStatuses.map(OrderStatus.fromWire).toSet()),
          ),
        ),
      if (out > 0)
        (
          icon: LucideIcons.shopping_cart,
          color: c.error,
          text: l.outOfStock,
          count: out,
          onTap: () => toInventory(StockFilter.out),
        ),
      if (low > 0)
        (
          icon: LucideIcons.triangle_exclamation_point,
          color: c.warning,
          text: l.lowStock,
          count: low,
          onTap: () => toInventory(StockFilter.low),
        ),
    ];

    return PageSection(
      title: l.needsAttention,
      child: Column(
        children: [
          for (final (i, t) in tasks.indexed)
            _Task(
              icon: t.icon,
              color: t.color,
              text: t.text,
              count: t.count,
              onTap: t.onTap,
              isLast: i == tasks.length - 1,
            ),
        ],
      ),
    );
  }
}

class _Task extends StatelessWidget {
  const _Task({
    required this.icon,
    required this.color,
    required this.text,
    required this.count,
    required this.onTap,
    required this.isLast,
  });

  final IconData icon;
  final Color color;
  final String text;
  final int count;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        decoration: BoxDecoration(
          border: isLast ? null : Border(bottom: BorderSide(color: c.border)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15.5, color: c.text),
              ),
            ),
            const SizedBox(width: 8),
            CountUp(
              count,
              format: (v) => '$v',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevron_right, size: 20, color: c.textDisabled),
          ],
        ),
      ),
    );
  }
}

/// One line of figures: what it is on the left, what it is worth on the right,
/// and how it moved or its share after that.
class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.format,
    this.deltaPercent,
    this.note,
    this.dot,
    this.onTap,
    this.isLast = false,
  });

  final String label;
  final num value;
  final String Function(num value) format;
  final num? deltaPercent;
  final String? note;
  final Color? dot;

  /// Where the row leads. Null leaves it plain text, without a chevron.
  final VoidCallback? onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    final row = Container(
      constraints: const BoxConstraints(minHeight: 50),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          if (dot != null) ...[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15.5, color: c.textSecondary),
            ),
          ),
          const SizedBox(width: 10),
          CountUp(
            value,
            format: format,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
              color: c.text,
            ),
          ),
          // One width, so the numbers of a section end on one line.
          if (deltaPercent != null || note != null)
            SizedBox(
              width: deltaPercent == null ? 52 : 76,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: deltaPercent == null
                      ? Text(
                          note!,
                          style: TextStyle(
                            fontSize: 14,
                            fontFeatures: kTabular,
                            color: c.textMuted,
                          ),
                        )
                      : _Delta(deltaPercent!),
                ),
              ),
            ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(LucideIcons.chevron_right, size: 20, color: c.textDisabled),
          ],
        ],
      ),
    );

    if (onTap == null) return row;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: row,
    );
  }
}

class _TopProductRow extends StatelessWidget {
  const _TopProductRow({
    required this.rank,
    required this.product,
    required this.isLast,
  });

  final int rank;
  final TopProduct product;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: c.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15.5, color: c.text),
                ),
                const SizedBox(height: 1),
                Text(
                  context.l.unitsSold(product.unitsSold.toInt()),
                  style: TextStyle(fontSize: 13, color: c.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          CountUp(
            product.revenue,
            format: _moneyTo(product.revenue, context.localeTag),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.text,
            ),
          ),
        ],
      ),
    );
  }
}

void openBehavior(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => const BehaviorScreen()));

/// Hands the period on screen to the OS share sheet as a CSV — which is how
/// it reaches the bookkeeper, who does not have a Komero login and does not
/// want one.
class _ExportButton extends ConsumerStatefulWidget {
  const _ExportButton({required this.stats});

  final DashboardStats stats;

  @override
  ConsumerState<_ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends ConsumerState<_ExportButton> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      await shareSalesCsv(
        context: context,
        stats: widget.stats,
        range: ref.read(statsRangeProvider),
        storeName:
            ref.read(storeBrandingProvider).value?.displayName ??
            ref.read(sessionProvider).domain ??
            'komero',
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return IconButton(
      tooltip: l.exportCsv,
      // Drawn at the page's edge, still a full-size target.
      padding: EdgeInsets.zero,
      alignment: AlignmentDirectional.centerEnd,
      onPressed: _busy ? null : _export,
      icon: _busy
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: c.textMuted,
              ),
            )
          : Icon(LucideIcons.share, size: 21, color: c.primary),
    );
  }
}
