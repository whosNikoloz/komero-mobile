import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../widgets/common.dart';
import '../../widgets/skeleton.dart';
import '../inventory/scanner_screen.dart';
import '../orders/order_detail_screen.dart';
import '../products/product_edit_screen.dart';
import '../shell/app_shell.dart' show navIndexProvider;
import '../store/blog_screen.dart';
import '../store/content_screens.dart';
import '../store/promotions_screen.dart';
import '../auth/access.dart';
import '../../models/perm.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;
import '../../widgets/product_thumb.dart';

/// What the search box currently holds, debounced by the field itself.
final searchQueryProvider = StateProvider.autoDispose((_) => '');

/// Which scope chip is on. [SearchScope.all] shows every section at once.
final searchScopeProvider = StateProvider.autoDispose((_) => SearchScope.all);

enum SearchScope { all, products, orders, pages }

/// The orders a text query is matched against. The backend has no order
/// search, so one page is pulled and filtered on the client — enough to find
/// what an operator was just looking at, which is what this box is for.
///
/// ponytail: first 50 orders only; move to a server-side endpoint if operators
/// start searching for older ones.
final _ordersPoolProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(orderRepositoryProvider).list(pageSize: 50),
);

final _productHitsProvider = FutureProvider.autoDispose((ref) async {
  final q = ref.watch(searchQueryProvider).trim();

  final me = ref.watch(meProvider).value;

  if (q.isEmpty || !(me?.can(Perm.productsView) ?? false)) {
    return const <Product>[];
  }

  return ref.watch(productRepositoryProvider).search(q, pageSize: 20);
});

final _orderHitsProvider = FutureProvider.autoDispose((ref) async {
  final q = ref.watch(searchQueryProvider).trim().toLowerCase();

  final me = ref.watch(meProvider).value;

  if (q.isEmpty || !(me?.can(Perm.ordersView) ?? false)) {
    return const <OrderSummary>[];
  }

  final page = await ref.watch(_ordersPoolProvider.future);

  return page.data
      .where(
        (o) =>
            o.id.toLowerCase().contains(q) ||
            (o.customerName ?? '').toLowerCase().contains(q),
      )
      .take(20)
      .toList();
});

/// Recent queries, newest first. Device-local, like every other preference.
class RecentSearches extends Notifier<List<String>> {
  static const _key = 'komero_recent_searches';
  static const _max = 8;

  @override
  List<String> build() {
    Future.microtask(() async {
      final p = await SharedPreferences.getInstance();
      state = p.getStringList(_key) ?? const [];
    });

    return const [];
  }

  Future<void> add(String term) async {
    final t = term.trim();

    if (t.isEmpty) return;

    state = [
      t,
      ...state.where((e) => e.toLowerCase() != t.toLowerCase()),
    ].take(_max).toList();
    (await SharedPreferences.getInstance()).setStringList(_key, state);
  }

  Future<void> clear() async {
    state = const [];
    (await SharedPreferences.getInstance()).remove(_key);
  }
}

final recentSearchesProvider = NotifierProvider<RecentSearches, List<String>>(
  RecentSearches.new,
);

/// Global search: one box over everything an operator can reach. Full screen
/// rather than a field inside a tab, because the point is to leave wherever
/// you are and land somewhere else.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Typing fires a request per keystroke otherwise. A quarter second is below
  /// what reads as lag and above the gap between two keys.
  void _onChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) ref.read(searchQueryProvider.notifier).state = value;
    });
  }

  void _submit(String value) {
    _debounce?.cancel();
    ref.read(searchQueryProvider.notifier).state = value;
    ref.read(recentSearchesProvider.notifier).add(value);
  }

  void _run(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.collapsed(offset: term.length);
    _submit(term);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final query = ref.watch(searchQueryProvider).trim();
    final scope = ref.watch(searchScopeProvider);
    final products = ref.watch(_productHitsProvider);
    final orders = ref.watch(_orderHitsProvider);
    final pages = _destinations(context, ref)
        .where(
          (d) =>
              query.isNotEmpty &&
              d.label.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  _CircleButton(
                    icon: LucideIcons.x,
                    label: l.cancel,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SearchField(
                      controller: _controller,
                      onChanged: _onChanged,
                      onSubmitted: _submit,
                      onClear: () {
                        _controller.clear();
                        _onChanged('');
                      },
                    ),
                  ),
                ],
              ),
            ),
            _ScopeBar(scope: scope),
            const SizedBox(height: 10),
            // The results live on their own rounded surface, so the list reads
            // as a sheet under the controls rather than as more of the header.
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: query.isEmpty
                    ? _RecentList(onPick: _run)
                    : _Results(
                        scope: scope,
                        products: products,
                        orders: orders,
                        pages: pages,
                        onOpen: () => _submit(_controller.text),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The box itself: search glyph, the query, and the scanner on the right —
/// scanning a barcode is a way of searching for a product, so it lives here
/// rather than in the nav.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final hasText = controller.text.isNotEmpty;

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        // Same reason as the cancel button: a white field on a white page is
        // a cursor floating next to a magnifier.
        color: c.surfaceHover,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 20, color: c.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: TextStyle(fontSize: 15, color: c.text),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                filled: false,
                hintText: l.search,
                hintStyle: TextStyle(fontSize: 15, color: c.textMuted),
              ),
            ),
          ),
          if (hasText)
            _FieldAction(
              icon: LucideIcons.circle_x,
              label: l.clearRecent,
              onTap: onClear,
            )
          else
            _FieldAction(
              icon: LucideIcons.camera,
              label: l.scanBarcode,
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ScannerScreen()),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FieldAction extends StatelessWidget {
  const _FieldAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(icon, size: 20, color: context.c.textMuted),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Semantics(
      label: label,
      button: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // Not inputBackground: that is white, and so is the page behind
            // it, so the button was a floating glyph with no button under it.
            color: c.surfaceHover,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: c.text),
        ),
      ),
    );
  }
}

/// All / Products / Orders / Navigation.
///
/// One segmented switch rather than four pills in a scroller: in Georgian the
/// four labels are wider than a phone, so the last one — Navigation — was cut
/// in half by the screen edge and nothing said it could be scrolled to.
///
/// The hit counts moved to the result headings. They do not fit a segment
/// next to a ten-character Georgian label, and they read better over the rows
/// they are counting anyway.
class _ScopeBar extends ConsumerWidget {
  const _ScopeBar({required this.scope});

  final SearchScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SegmentedSwitch(
        labels: [
          for (final s in SearchScope.values)
            switch (s) {
              SearchScope.all => l.all,
              SearchScope.products => l.products,
              SearchScope.orders => l.orders,
              SearchScope.pages => l.navigation,
            },
        ],
        selected: SearchScope.values.indexOf(scope),
        onSelect: (i) => ref.read(searchScopeProvider.notifier).state =
            SearchScope.values[i],
      ),
    );
  }
}

/// What you searched for before, as tappable rows — an empty box is otherwise
/// a dead end.
class _RecentList extends ConsumerWidget {
  const _RecentList({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final recent = ref.watch(recentSearchesProvider);

    if (recent.isEmpty) {
      return EmptyState(
        message: l.noRecentSearches,
        icon: LucideIcons.search,
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l.recentSearches.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.7,
                    color: c.textMuted,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(recentSearchesProvider.notifier).clear(),
                child: Text(l.clearRecent),
              ),
            ],
          ),
        ),
        for (final term in recent)
          ListTile(
            leading: Icon(LucideIcons.rotate_ccw_clock, color: c.textMuted),
            title: Text(term, style: TextStyle(fontSize: 15, color: c.text)),
            onTap: () => onPick(term),
          ),
      ],
    );
  }
}

/// The hits themselves, grouped by kind. Each section only appears when the
/// active scope asks for it and it actually found something.
class _Results extends StatelessWidget {
  const _Results({
    required this.scope,
    required this.products,
    required this.orders,
    required this.pages,
    required this.onOpen,
  });

  final SearchScope scope;
  final AsyncValue<List<Product>> products;
  final AsyncValue<List<OrderSummary>> orders;
  final List<_Destination> pages;
  final VoidCallback onOpen;

  bool _wants(SearchScope s) => scope == SearchScope.all || scope == s;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final productHits = products.value ?? const <Product>[];
    final orderHits = orders.value ?? const <OrderSummary>[];
    final busy = products.isLoading || orders.isLoading;

    final sections = <Widget>[
      if (_wants(SearchScope.products) && productHits.isNotEmpty) ...[
        _SectionLabel(l.products, productHits.length),
        for (final p in productHits)
          _Hit(
            leading: ProductThumb(
              productId: p.id,
              path: p.coverImage,
              size: 40,
            ),
            title: p.name,
            subtitleLeading: ProductPriceText(
              price: p.price,
              discountPrice: p.discountPrice,
              fontSize: 13,
              color: c.textMuted,
            ),
            subtitle: p.sku?.isNotEmpty == true ? p.sku! : null,
            onTap: () {
              onOpen();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ProductEditScreen(productId: p.id),
                ),
              );
            },
          ),
      ],
      if (_wants(SearchScope.orders) && orderHits.isNotEmpty) ...[
        _SectionLabel(l.orders, orderHits.length),
        for (final o in orderHits)
          _Hit(
            leading: EntityThumb(
              path: o.coverImage,
              size: 40,
              icon: LucideIcons.receipt_text,
            ),
            title: o.customerName?.isNotEmpty == true
                ? o.customerName!
                : '#${o.id}',
            subtitle: money(o.total, locale: context.localeTag),
            trailing: StatusBadge(o.status),
            onTap: () {
              onOpen();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => OrderDetailScreen(orderId: o.id),
                ),
              );
            },
          ),
      ],
      if (_wants(SearchScope.pages) && pages.isNotEmpty) ...[
        _SectionLabel(l.navigation, pages.length),
        for (final d in pages)
          _Hit(
            leading: EntityThumb(size: 40, icon: d.icon),
            title: d.label,
            onTap: () {
              onOpen();
              d.go();
            },
          ),
      ],
    ];

    if (sections.isEmpty) {
      return busy
          ? const SkeletonList(hasThumb: true, rows: 5)
          : EmptyState(message: l.noResults, icon: LucideIcons.search_x);
    }

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: sections,
        ),
        if (busy)
          LinearProgressIndicator(minHeight: 2, backgroundColor: c.card),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, [this.count]);

  final String text;

  /// How many hits are under this heading — where the scope row used to carry
  /// them, back when it was four pills wide enough to hold a number.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Row(
        children: [
          Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
              color: c.textMuted,
            ),
          ),
          if (count != null && count! > 0) ...[
            const SizedBox(width: 7),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: c.textDisabled,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One result line — same metrics whatever it points at, so a list mixing
/// products, orders and screens still scans as one column.
class _Hit extends StatelessWidget {
  const _Hit({
    required this.leading,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.subtitleLeading,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String? subtitle;

  /// Drawn at the head of the subtitle line, for the bits a plain string
  /// cannot carry — a sale price in its own colour.
  final Widget? subtitleLeading;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                      color: c.text,
                    ),
                  ),
                  if (subtitleLeading != null ||
                      subtitle?.isNotEmpty == true) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (subtitleLeading != null)
                          Flexible(child: subtitleLeading!),
                        if (subtitleLeading != null &&
                            subtitle?.isNotEmpty == true)
                          Text(
                            '  •  ',
                            style: TextStyle(
                              fontSize: 13,
                              color: c.textDisabled,
                            ),
                          ),
                        if (subtitle?.isNotEmpty == true)
                          Flexible(
                            child: Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

typedef _Destination = ({String label, IconData icon, VoidCallback go});

/// The screens the box can jump to. A tab is reached by closing search and
/// switching the shell; anything without a tab is pushed in search's place.
List<_Destination> _destinations(BuildContext context, WidgetRef ref) {
  final l = context.l;

  void tab(int index) {
    ref.read(navIndexProvider.notifier).state = index;
    Navigator.of(context).pop();
  }

  void push(Widget screen) {
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => screen));
  }

  return [
    if (ref.allowed(Perm.analyticsView))
    (icon: LucideIcons.chart_no_axes_combined, label: l.navHome, go: () => tab(0)),
    if (ref.allowed(Perm.ordersView))
    (icon: LucideIcons.receipt_text, label: l.navOrders, go: () => tab(1)),
    if (ref.allowed(Perm.inventoryView))
    (icon: LucideIcons.warehouse, label: l.navInventory, go: () => tab(2)),
    if (ref.allowed(Perm.productsView))
    (icon: LucideIcons.package, label: l.navProducts, go: () => tab(3)),
    (icon: LucideIcons.settings, label: l.navSettings, go: () => tab(4)),
    if (ref.allowed(Perm.promotionsView))
    (
      icon: LucideIcons.badge_percent,
      label: l.promotions,
      go: () => push(const PromotionsScreen()),
    ),
    if (ref.allowed(Perm.blogView))
    (
      icon: LucideIcons.newspaper,
      label: l.blog,
      go: () => push(const BlogScreen()),
    ),
    if (ref.allowed(Perm.faqsView))
    (
      icon: LucideIcons.circle_question_mark,
      label: l.faqs,
      go: () => push(const FaqsScreen()),
    ),
  ];
}
