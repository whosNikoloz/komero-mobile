import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/app_lock.dart';
import '../../core/home_widgets.dart';
import '../../core/net/api_client.dart';
import '../../core/net/offline_queue.dart';
import '../../core/notifications.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/order_stream.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../dashboard/behavior_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../inventory/count_detail_screen.dart';
import '../inventory/counts_screen.dart';
import '../inventory/inventory_screen.dart';
import '../inventory/scanner_screen.dart';
import '../inventory/transfers_screen.dart';
import '../orders/order_detail_screen.dart';
import '../orders/order_filter.dart';
import '../orders/orders_screen.dart';
import '../products/products_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import '../auth/access.dart';
import '../../models/order.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';
import 'app_route.dart';

/// What a tab's scroll view leaves below its last row to clear the floating
/// nav: the pill, the padding around it, and a little air. The nav floats over
/// the body rather than sitting in a slot of its own, so nothing reserves this
/// space for a screen — each one adds it as bottom padding.
const kNavClearance = 90.0;

/// The same clearance, but measured rather than assumed.
///
/// [kNavClearance] only covers the nav pill. The offline banner sits in the
/// same slot above it and appears whenever a write is waiting for a signal, and
/// on those days a constant is short by the height of that banner — which is
/// how the Komero byline at the end of Settings ended up under the nav again
/// after the constant was already raised once for it.
///
/// `extendBody` makes the Scaffold report the real height of everything in that
/// slot as the body's bottom padding, so asking is both cheaper and correct.
/// Floored at [kNavClearance] so a context that never saw it cannot come out
/// worse than the constant.
double navClearanceOf(BuildContext context) =>
    math.max(kNavClearance, MediaQuery.paddingOf(context).bottom + 16);

/// Which tab is on screen. A provider rather than local state so Home's task
/// rows can send the operator to Orders or Inventory — a dashboard that only
/// reports numbers is a poster; one that routes you to the work is a dashboard.
final navIndexProvider = StateProvider((_) => 0);

/// Bottom-nav shell. Each tab keeps its own scroll position and state via
/// IndexedStack, which is what makes the app feel native rather than like a
/// page router.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  late final StreamSubscription<DroppedWrite> _dropped;
  late final ProviderSubscription<AppRoute?> _routes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dropped = OfflineQueue.dropped.listen(_onDropped);
    KomeroApi.offline.addListener(_onSignal);
    // On the container, not `ref`: Riverpod pauses a widget's own listeners
    // while another screen covers it, and a widget is tapped with any screen
    // open.
    _routes = ProviderScope.containerOf(context, listen: false).listen(
      pendingRouteProvider,
      (_, _) => _takeRoute(),
      fireImmediately: true,
    );
    // Whatever is left over from last time goes out as soon as there is an
    // app to send it from.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushQueue();
      _refreshFollowed();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dropped.cancel();
    _routes.close();
    KomeroApi.offline.removeListener(_onSignal);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back to the app is the one moment we know something changed
    // about the world outside it — including, usually, the signal. Cheaper
    // and more reliable than watching connectivity, which reports a captive
    // wifi portal as a connection.
    if (state == AppLifecycleState.resumed) {
      _flushQueue();
      _refreshFollowed();
      _takeRoute();
    }

    // On the way to the Home Screen, where the widgets are: what was just done
    // in the app should already be on them.
    if (state == AppLifecycleState.paused) HomeWidgets.reload();
  }

  /// Followed orders missed whatever happened while the app was away.
  Future<void> _refreshFollowed() async {
    const prefix = 'order:';

    for (final id in await LiveActivity.running()) {
      if (!id.startsWith(prefix) || !mounted) continue;

      try {
        final order = await ref
            .read(orderRepositoryProvider)
            .byId(id.substring(prefix.length));

        if (!mounted) return;

        await syncFollowedOrder(
          order.id,
          order.status,
          label: context.l.orderStatusLabel(order.status),
        );
      } on ApiException {
        // No signal, or an order of another store: it keeps its last state.
      }
    }
  }

  bool _routing = false;

  /// Later rather than now: this is also called while building. A link can
  /// arrive a moment before the app is back in front and locks itself; then it
  /// stays where it is until the lock is opened.
  void _takeRoute() => Future(() {
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        ref.read(lockProvider).locked) {
      return;
    }

    final route = ref.read(pendingRouteProvider);

    if (route != null) _open(route);
  });

  /// Goes where a widget pointed.
  Future<void> _open(AppRoute route) async {
    if (_routing) return;

    _routing = true;
    // Taken before the work, so a rebuild does not open it twice.
    ref.read(pendingRouteProvider.notifier).set(null);

    try {
      final messenger = ScaffoldMessenger.of(context);
      final l = context.l;
      final store = route.store;

      if (store != null && store != ref.read(sessionProvider).domain) {
        // The link may come from anywhere: only a store this account has.
        final stores = await ref.read(authRepositoryProvider).myStores();

        if (!mounted) return;

        if (!stores.any((s) => s.domain == store)) {
          messenger.showSnackBar(SnackBar(content: Text(l.storeSwitchFailed)));

          return;
        }

        await ref.read(sessionProvider.notifier).switchTo(store);

        if (!mounted) return;
      }

      final permission = route.screen.permission;

      if (permission != null) {
        final me = await ref.read(meProvider.future);

        if (!mounted) return;

        if (!me.can(permission)) {
          messenger.showSnackBar(SnackBar(content: Text(l.permissionDenied)));

          return;
        }
      }

      _show(route);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      _routing = false;
      // Another one tapped in the meantime.
      _takeRoute();
    }
  }

  void _show(AppRoute route) {
    final navigator = Navigator.of(context);

    navigator.popUntil((r) => r.isFirst);

    void tab(int index) => ref.read(navIndexProvider.notifier).state = index;

    void push(int under, Widget screen) {
      tab(under);
      navigator.push(MaterialPageRoute(builder: (_) => screen));
    }

    void orders(OrderFilter filter) {
      ref.read(orderFilterProvider.notifier).state = filter;
      tab(1);
    }

    void stock(StockFilter filter) {
      ref.read(stockFilterProvider.notifier).state = filter;
      ref.invalidate(stockListFilterProvider);
      tab(2);
    }

    switch (route.screen) {
      case AppScreen.home:
        tab(0);
      case AppScreen.orders:
        orders(const OrderFilter());
      case AppScreen.pending:
        orders(
          const OrderFilter(
            statuses: {
              OrderStatus.pending,
              OrderStatus.paid,
              OrderStatus.processing,
            },
          ),
        );
      case AppScreen.order:
        push(1, OrderDetailScreen(orderId: route.id!));
      case AppScreen.inventory:
        stock(StockFilter.all);
      case AppScreen.lowStock:
        stock(StockFilter.low);
      case AppScreen.outOfStock:
        stock(StockFilter.out);
      case AppScreen.products:
        tab(3);
      case AppScreen.scanner:
        push(2, const ScannerScreen());
      case AppScreen.search:
        navigator.push(
          MaterialPageRoute(builder: (_) => const SearchScreen()),
        );
      case AppScreen.counts:
        push(2, const CountsScreen());
      case AppScreen.count:
        push(2, CountDetailScreen(countId: route.id!));
      case AppScreen.transfers:
        push(2, const TransfersScreen());
      case AppScreen.visitors:
        push(0, const BehaviorScreen());
    }
  }

  /// Work saved offline that the server then refused: it is gone from the
  /// queue, and only the operator can do something about it.
  void _onDropped(DroppedWrite dropped) {
    if (!mounted) return;

    final reason = dropped.reason;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${dropped.write.label}: '
          '${context.l.transferError(reason.errorCode) ?? reason.message}',
        ),
      ),
    );
  }

  /// The signal is back: whatever was made without it goes out now.
  void _onSignal() {
    if (!KomeroApi.offline.value) _flushQueue();
  }

  Future<void> _flushQueue() async {
    final api = ref.read(apiProvider);

    await OfflineQueue.flush(api.replay);

    if (!mounted || OfflineQueue.pending.value.isNotEmpty) return;

    // What just landed is not what the screens are showing.
    ref.invalidate(ordersProvider);
    reloadStock(ref);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    // The tabs the operator may open; all of them until the session is known,
    // so the bar does not fill in piece by piece. Settings is everyone's.
    final known = ref.watch(meProvider).value != null;
    final open = [
      for (final keys in _tabPermissions)
        !known || keys.isEmpty || keys.any(ref.allowed),
    ];
    final asked = ref.watch(navIndexProvider);
    final index = open[asked] ? asked : open.indexOf(true);

    // Starting these here, once, keeps the alert wiring alive for the whole
    // signed-in session regardless of which tab is on screen.
    // Only for who may see what they announce.
    if (ref.allowed(Perm.ordersView)) {
      ref.watch(orderAlertsProvider);
      // The same events move the widgets and a followed order.
      ref.listen(orderEventsProvider, (_, next) {
        final event = next.value;

        if (event == null) return;

        HomeWidgets.reload();
        syncFollowedOrder(
          event.orderId,
          event.currentStatus,
          label: l.orderStatusLabel(event.currentStatus),
        );
      });
    }
    if (ref.allowed(Perm.inventoryView)) ref.watch(lowStockAlertProvider);

    // Tapping an order notification opens that order. The shell is the lowest
    // widget that is always mounted while signed in, so it owns this rather
    // than a global navigator key.
    ref.listen(orderTapsProvider, (_, next) {
      final orderId = next.value;

      if (orderId == null || !context.mounted) return;

      // Land on Orders, so Back has somewhere to go.
      ref.read(navIndexProvider.notifier).state = 1;

      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: orderId)),
      );
    });

    return Scaffold(
      // The nav floats over the body rather than occupying a slot, so each
      // tab's scroll view leaves [kNavClearance] below its last row to stay
      // reachable — nothing reserves that space for them.
      extendBody: true,
      body: _LazyTabs(
        index: index,
        builders: const [
          DashboardScreen.new,
          OrdersScreen.new,
          InventoryScreen.new,
          ProductsScreen.new,
          SettingsScreen.new,
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PendingBar(onSend: _flushQueue),
          _FloatingNav(
            index: index,
            open: open,
            onSelect: (i) {
              if (i == index) return;

              // The tick an iPhone gives when a selection moves — it is what makes
              // changing tab feel like moving a physical control rather than
              // repainting a screen. selectionClick, not an impact: this is a
              // choice changing, not something landing.
              HapticFeedback.selectionClick();
              ref.read(navIndexProvider.notifier).state = i;
            },
            // Search is the one control an operator reaches for from anywhere and
            // it is not a destination — a detached button is where it belongs.
            // The scanner moved inside the search field: scanning a barcode is a
            // way of searching for a product, not a separate errand.
            onSearch: () {
              HapticFeedback.lightImpact();
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SearchScreen()));
            },
            items: [
              (
                icon: LucideIcons.chart_no_axes_combined,
                selected: LucideIcons.chart_no_axes_combined,
                label: l.navHome,
              ),
              (
                icon: LucideIcons.receipt_text,
                selected: LucideIcons.receipt_text,
                label: l.navOrders,
              ),
              (
                icon: LucideIcons.warehouse,
                selected: LucideIcons.warehouse,
                label: l.navInventory,
              ),
              (
                icon: LucideIcons.package,
                selected: LucideIcons.package,
                label: l.navProducts,
              ),
              (
                icon: LucideIcons.settings,
                selected: LucideIcons.settings,
                label: l.navSettings,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What an operator wrote with no signal, and a way to push it out now.
///
/// Above the nav rather than inside a screen: the write could have been made
/// on any tab, and the one thing worse than losing it is keeping it without
/// saying so.
class _PendingBar extends StatelessWidget {
  const _PendingBar({required this.onSend});

  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return ValueListenableBuilder<List<PendingWrite>>(
      valueListenable: OfflineQueue.pending,
      builder: (context, pending, _) {
        if (pending.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Material(
            color: c.warning.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  Icon(LucideIcons.cloud_off, size: 16, color: c.warning),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      l.pendingWrites(pending.length),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onSend,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: c.primary,
                    ),
                    child: Text(l.sendNow),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// An IndexedStack that builds a tab the first time it is opened and keeps it
/// alive after.
///
/// A plain IndexedStack builds all five at once, so opening the app mounted
/// Orders, Inventory, Products and Settings behind Home — five screens' worth
/// of widgets and, worse, five screens' worth of requests competing with the
/// one the operator is actually waiting to read.
class _LazyTabs extends StatefulWidget {
  const _LazyTabs({required this.index, required this.builders});

  final int index;
  final List<Widget Function()> builders;

  @override
  State<_LazyTabs> createState() => _LazyTabsState();
}

class _LazyTabsState extends State<_LazyTabs> {
  late final _built = <int, Widget>{};

  @override
  Widget build(BuildContext context) {
    _built[widget.index] ??= widget.builders[widget.index]();

    return IndexedStack(
      // IndexedStack shows one child by position, so every tab needs a slot
      // whether or not it has been opened; the unopened ones are nothing.
      index: widget.index,
      children: [
        for (var i = 0; i < widget.builders.length; i++)
          _built[i] ?? const SizedBox.shrink(),
      ],
    );
  }
}

/// What opens each tab, any of the keys. Products is also the way into
/// categories, brands and variant groups.
const _tabPermissions = <List<String>>[
  [Perm.analyticsView],
  [Perm.ordersView],
  [Perm.inventoryView],
  [Perm.productsView, 'categories.view', 'brands.view', 'groups.view'],
  [],
];

typedef _NavItem = ({IconData icon, IconData selected, String label});

/// Three detached groups rather than one bar: a round action on each side and
/// the destinations in a pill between them. It reads as a set of app controls
/// floating over the screen instead of as OS chrome, and the round buttons put
/// the two one-handed actions — search, and the account — under the thumbs.
///
/// Labels are dropped for width, so each control carries its label as a
/// semantics label and a tooltip: the name must still reach a screen reader
/// and a long-press.
class _FloatingNav extends StatelessWidget {
  const _FloatingNav({
    required this.index,
    required this.open,
    required this.onSelect,
    required this.onSearch,
    required this.items,
  });

  final int index;

  /// Which of [items] the operator may open; the others are left out.
  final List<bool> open;
  final ValueChanged<int> onSelect;
  final VoidCallback onSearch;
  final List<_NavItem> items;

  /// The last destination is the account, which sits in its own circle on the
  /// right rather than inside the pill.
  static const _accountIndex = 4;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final account = items[_accountIndex];
    final shown = [
      for (var i = 0; i < items.length; i++)
        if (i != _accountIndex && open[i]) i,
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Row(
          children: [
            _Floating(
              width: _Floating.height,
              child: _IconTap(
                icon: LucideIcons.search,
                label: l.search,
                onTap: onSearch,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Floating(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (shown.isNotEmpty) _marker(context, shown),
                    Row(
                      children: [
                        for (final i in shown)
                          Expanded(
                            child: _NavButton(
                              item: items[i],
                              isSelected: i == index,
                              onTap: () => onSelect(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            _Floating(
              width: _Floating.height,
              child: _IconTap(
                icon: index == _accountIndex ? account.selected : account.icon,
                label: account.label,
                isSelected: index == _accountIndex,
                onTap: () => onSelect(_accountIndex),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The one disc under the selected icon: it travels to the next one instead
  /// of going out here and coming on there. On the account it fades where it is.
  Widget _marker(BuildContext context, List<int> shown) {
    final at = shown.indexOf(index);
    final still = MediaQuery.disableAnimationsOf(context);

    return AnimatedOpacity(
      opacity: at < 0 ? 0 : 1,
      duration: const Duration(milliseconds: 160),
      child: AnimatedAlign(
        duration: Duration(milliseconds: still ? 0 : 380),
        curve: const Cubic(0.16, 1, 0.3, 1),
        alignment: Alignment(
          shown.length == 1 || at < 0 ? 0 : at / (shown.length - 1) * 2 - 1,
          0,
        ),
        child: FractionallySizedBox(
          widthFactor: 1 / shown.length,
          child: Center(
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: context.c.primary.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The surface all three groups share — one place owns what floating looks
/// like, so the circles and the pill can never drift apart.
///
/// ponytail: this was glass — three translucent surfaces over a
/// BackdropFilter. A backdrop blur re-reads everything painted behind it on
/// every frame, and the nav sits over the one part of the app that is always
/// moving, so the whole list scroll was paying for it. Opaque card with one
/// shadow reads the same at a glance and costs nothing per frame. Put the
/// blur back only if a profile says the GPU has room for it.
class _Floating extends StatelessWidget {
  const _Floating({required this.child, this.width});

  final Widget child;
  final double? width;

  static const height = 58.0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final radius = BorderRadius.circular(height / 2);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: radius,
        border: Border.all(color: c.border),
        // One wide soft layer for the drop. The second, tight one it used to
        // carry was a contact edge nobody looks for on a floating control.
        boxShadow: [
          BoxShadow(
            color: c.overlay.withValues(alpha: 0.16),
            blurRadius: 20,
            spreadRadius: -2,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// A bare icon inside one of the round buttons.
class _IconTap extends StatelessWidget {
  const _IconTap({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isSelected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Semantics(
      label: label,
      selected: isSelected,
      button: true,
      child: Tooltip(
        message: label,
        child: Press(
          scale: 0.86,
          child: InkWell(
            onTap: onTap,
            // The icon giving way is the answer; a grey plate would be a second.
            highlightColor: Colors.transparent,
            customBorder: const CircleBorder(),
            child: Center(
              child: Icon(
                icon,
                size: 23,
                color: isSelected ? c.primary : c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final _NavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Semantics(
      label: item.label,
      selected: isSelected,
      button: true,
      child: Tooltip(
        message: item.label,
        child: Press(
          scale: 0.86,
          child: InkWell(
            onTap: onTap,
            // The icon giving way is the answer; a grey plate would be a second.
            highlightColor: Colors.transparent,
            customBorder: const CircleBorder(),
            child: Center(
              child: Icon(
                isSelected ? item.selected : item.icon,
                size: 24,
                color: isSelected ? c.primary : c.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
