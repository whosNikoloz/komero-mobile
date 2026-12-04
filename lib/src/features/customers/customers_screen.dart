import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
import '../../data/admin_repositories.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/me.dart';
import '../../models/order.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/common.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;
import '../orders/order_detail_screen.dart';

/// How many customers the list has asked for. `api/Customer` is paged and has
/// no search parameter, so "load more" raises this rather than stitching pages
/// together on the device — one request, one list, no pagination state to get
/// wrong.
final customerLimitProvider = StateProvider.autoDispose((_) => 40);

final customersProvider = FutureProvider.autoDispose((ref) {
  final limit = ref.watch(customerLimitProvider);

  return ref
      .watch(customerRepositoryProvider)
      .list(pageSize: limit);
});

final customerSearchProvider = StateProvider.autoDispose((_) => '');

/// Orders placed by one customer, newest first as the backend sends them.
final customerOrdersProvider =
    FutureProvider.autoDispose.family<List<OrderSummary>, String>(
  (ref, customerId) =>
      ref.watch(orderRepositoryProvider).byCustomer(customerId),
);

/// Who buys from the store: what they spent, how to reach them, and what they
/// have ordered. Read-only on the phone — the web panel edits the record, and
/// an operator in the shop needs the phone number and the order history, not
/// an edit form.
class CustomersScreen extends ConsumerWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final canView = ref.watch(meProvider).value?.can(Perm.customers) ?? false;
    final query = ref.watch(customerSearchProvider).trim().toLowerCase();
    final customers = ref.watch(customersProvider);

    if (!canView) {
      return AppScaffold(
        title: l.customers,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              l.permissionDenied,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.textMuted),
            ),
          ),
        ),
      );
    }

    return AppScaffold(
      title: l.customers,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search, size: 20),
                hintText: l.searchCustomers,
                isDense: true,
              ),
              onChanged: (v) =>
                  ref.read(customerSearchProvider.notifier).state = v,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(customersProvider);
                await ref.read(customersProvider.future);
              },
              child: AsyncView(
                value: customers,
                onRetry: () => ref.invalidate(customersProvider),
                data: (page) {
                  final rows = query.isEmpty
                      ? page.items
                      : page.items
                          .where(
                            (cust) =>
                                cust.name.toLowerCase().contains(query) ||
                                cust.email.toLowerCase().contains(query) ||
                                cust.phone.contains(query),
                          )
                          .toList();

                  if (rows.isEmpty) {
                    return EmptyState(
                      message: l.noResults,
                      icon: Icons.people_outline,
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
                    // One extra row for the counter, which doubles as the
                    // "load more" when the server has more than we asked for.
                    itemCount: rows.length + 1,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, indent: 16, color: c.border),
                    itemBuilder: (_, i) => i == rows.length
                        ? _Footer(total: page.total, shown: page.items.length)
                        : _CustomerTile(customer: rows[i]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Footer extends ConsumerWidget {
  const _Footer({required this.total, required this.shown});

  final int total;
  final int shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          Text(
            l.showingOf(shown, total),
            style: TextStyle(fontSize: 12, color: c.textMuted),
          ),
          if (shown < total) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () =>
                  ref.read(customerLimitProvider.notifier).state = shown + 40,
              child: Text(l.loadMore),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tag = context.localeTag;
    final contact = [
      if (customer.email.isNotEmpty) customer.email,
      if (customer.phone.isNotEmpty) customer.phone,
    ].join(' · ');

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
      title: Text(
        customer.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: c.text,
        ),
      ),
      subtitle: contact.isEmpty
          ? null
          : Text(
              contact,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.textMuted),
            ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            money(customer.totalSpent, locale: tag),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: c.text,
            ),
          ),
          Text(
            context.l.ordersCount(customer.ordersCount.toInt()),
            style: TextStyle(fontSize: 11, color: c.textMuted),
          ),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CustomerDetailScreen(customer: customer),
        ),
      ),
    );
  }
}

/// One customer: how to reach them, what they are worth, and every order they
/// have placed — each one a tap away from the order itself.
class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final tag = context.localeTag;
    final orders = ref.watch(customerOrdersProvider(customer.id));

    return Scaffold(
      appBar: AppBar(title: Text(customer.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer.name,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                if (customer.joinDate case final joined?) ...[
                  const SizedBox(height: 4),
                  Text(
                    l.customerSince(shortDate(joined, locale: tag)),
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _Figure(
                        label: l.totalSpent,
                        value: money(customer.totalSpent, locale: tag),
                      ),
                    ),
                    Expanded(
                      child: _Figure(
                        label: l.orders,
                        value: '${customer.ordersCount.toInt()}',
                      ),
                    ),
                  ],
                ),
                if (customer.phone.isNotEmpty ||
                    customer.email.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (customer.phone.isNotEmpty)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _launch('tel:${customer.phone}'),
                            icon: const Icon(Icons.call_outlined, size: 18),
                            label: Text(l.callCustomer),
                          ),
                        ),
                      if (customer.phone.isNotEmpty &&
                          customer.email.isNotEmpty)
                        const SizedBox(width: 10),
                      if (customer.email.isNotEmpty)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _launch('mailto:${customer.email}'),
                            icon: const Icon(Icons.mail_outline, size: 18),
                            label: Text(l.emailCustomer),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionTitle(l.orders),
          AsyncView(
            value: orders,
            loading: const SkeletonList(rows: 3, padding: EdgeInsets.zero),
            onRetry: () => ref.invalidate(customerOrdersProvider(customer.id)),
            data: (list) => list.isEmpty
                ? Panel(
                    child: Text(
                      l.noResults,
                      style: TextStyle(fontSize: 13, color: c.textMuted),
                    ),
                  )
                : Panel(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final (i, o) in list.indexed)
                          Container(
                            decoration: BoxDecoration(
                              border: i == list.length - 1
                                  ? null
                                  : Border(
                                      bottom: BorderSide(color: c.border),
                                    ),
                            ),
                            child: ListTile(
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              title: Text(
                                l.orderNumber(o.id.split('-').first),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                              subtitle: Text(
                                shortDate(o.date, locale: tag),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: c.textMuted,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    money(o.total, locale: tag),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: c.text,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  StatusBadge(o.status),
                                ],
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      OrderDetailScreen(orderId: o.id),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  static Future<void> _launch(String uri) async {
    final parsed = Uri.parse(uri);

    if (await canLaunchUrl(parsed)) await launchUrl(parsed);
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: c.text,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 11, color: c.textMuted)),
      ],
    );
  }
}
