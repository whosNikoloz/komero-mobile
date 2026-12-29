import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/order_stream.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/order.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/skeleton.dart';
import '../shell/app_shell.dart' show kNavClearance;
import 'order_detail_screen.dart';
import 'order_filter.dart';
import 'order_filter_sheet.dart';
import '../../widgets/press.dart';

/// Paged order list that appends as the operator scrolls.
class OrdersController extends AsyncNotifier<List<OrderSummary>> {
  int _page = 1;
  bool _hasMore = true;
  bool _loadingMore = false;

  bool get hasMore => _hasMore;

  @override
  Future<List<OrderSummary>> build() async {
    _page = 1;

    final channel = ref.watch(orderFilterProvider).channel;
    final result = await ref
        .watch(orderRepositoryProvider)
        .list(page: 1, channel: channel);

    _hasMore = result.hasMore;

    return result.data;
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;

    _loadingMore = true;

    try {
      final result = await ref
          .read(orderRepositoryProvider)
          .list(
            page: _page + 1,
            channel: ref.read(orderFilterProvider).channel,
          );

      _page++;
      _hasMore = result.hasMore;
      state = AsyncData([...(state.value ?? []), ...result.data]);
    } catch (_) {
      // Keep what is already on screen; the operator can pull to refresh.
    } finally {
      _loadingMore = false;
    }
  }
}

final ordersProvider =
    AsyncNotifierProvider<OrdersController, List<OrderSummary>>(
      OrdersController.new,
    );

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final orders = ref.watch(ordersProvider);
    final filter = ref.watch(orderFilterProvider);

    // A live order event means the list on screen is stale.
    ref.listen(orderEventsProvider, (_, _) => ref.invalidate(ordersProvider));

    return AppScaffold(
      title: l.orders,
      actions: [
        IconButton(
          tooltip: l.orderFilters,
          onPressed: () async {
            final next = await showOrderFilterSheet(context, current: filter);

            if (next == null) return;

            ref.read(orderFilterProvider.notifier).state = next;

            // Only the channel is a server-side filter; the rest narrow what
            // is already loaded, so a refetch would be wasted work.
            if (filter.needsRefetch(next)) ref.invalidate(ordersProvider);
          },
          icon: Badge(
            isLabelVisible: filter.activeCount > 0,
            label: Text('${filter.activeCount}'),
            backgroundColor: context.c.primary,
            textColor: context.c.primaryForeground,
            child: const Icon(LucideIcons.sliders_horizontal),
          ),
        ),
        const SizedBox(width: 8),
      ],
      body: PullRefresh(
        onRefresh: () async {
          ref.invalidate(ordersProvider);
          await ref.read(ordersProvider.future);
        },
        child: AsyncView(
          value: orders,
          loading: const SkeletonList(),
          onRetry: () => ref.invalidate(ordersProvider),
          data: (all) {
            final list = all.where(filter.matches).toList();

            if (list.isEmpty) {
              // Nothing in the pages loaded so far matches — but a filter is
              // matched on the device, so "none here" is not "none at all"
              // while the server still has pages. Keep pulling rather than
              // telling the operator their orders do not exist.
              if (ref.read(ordersProvider.notifier).hasMore) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) ref.read(ordersProvider.notifier).loadMore();
                });

                return const SkeletonList(hasThumb: false);
              }

              return EmptyState(
                message: l.noResults,
                icon: LucideIcons.receipt_text,
              );
            }

            return ListView.separated(
              // No side padding and no per-row card: the rows run the full
              // width of the sheet and a hairline separates them, which is how
              // a list of records reads on a phone. Boxing every order in its
              // own rounded panel made ten orders look like ten adverts.
              padding: const EdgeInsets.only(top: 8, bottom: kNavClearance),
              itemCount: list.length + 1,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                indent: 20,
                color: context.c.border,
              ),
              itemBuilder: (context, i) {
                if (i == list.length) {
                  if (!ref.read(ordersProvider.notifier).hasMore) {
                    return const SizedBox(height: 8);
                  }

                  // The footer is only built when the list has scrolled far
                  // enough to need it, so building it *is* the signal to fetch
                  // the next page. A scroll-offset listener got this wrong
                  // whenever a filter was on: the statuses are matched on the
                  // device, so twenty loaded orders can be three rows on
                  // screen, the list never scrolls, and the operator is shown
                  // three of the orders they asked for with no way to reach
                  // the rest.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) ref.read(ordersProvider.notifier).loadMore();
                  });

                  // Two more rows of bones: the list grows into them rather
                  // than pushing a spinner along in front of it.
                  return const SkeletonList(rows: 2, padding: EdgeInsets.zero);
                }

                return _OrderRow(order: list[i]);
              },
            );
          },
        ),
      ),
    );
  }
}

/// One order as two lines: who and how much on top, what and when below.
///
/// Deliberately without a thumbnail. Most orders have no usable cover image,
/// so the column became the same receipt glyph repeated down the screen — 48dp
/// of row height per order spent saying nothing. The money is the thing an
/// operator scans for, so it gets the right edge and the heaviest weight.
class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order});

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: order.id)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 11, 20, 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.customerName?.isNotEmpty == true
                        ? order.customerName!
                        : l.guestOrder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${l.itemCount(order.items)}  ·  '
                          '${shortDate(order.date, locale: tag)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.2,
                            color: c.textMuted,
                          ),
                        ),
                      ),
                      // An order holding a pre-ordered line cannot ship until
                      // the goods land, which is the one thing about it an
                      // operator has to know before opening it.
                      if (order.hasPreOrder) ...[
                        const SizedBox(width: 8),
                        Icon(LucideIcons.clock, size: 12, color: c.warning),
                        const SizedBox(width: 3),
                        Text(
                          l.preOrder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: c.warning,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  money(order.total, locale: tag),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 3),
                StatusBadge(order.status),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
