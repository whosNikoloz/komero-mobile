import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/stats.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/figures.dart';
import '../../widgets/skeleton.dart';
import 'ai_conversations_screen.dart';
import 'stats_range.dart';
import '../../widgets/select.dart';
import '../../widgets/press.dart';
import '../../widgets/product_thumb.dart';

/// Everything on this screen is read over the shared period, so each provider
/// watches the range and nothing has to be invalidated by hand when it moves.
final behaviorOverviewProvider = FutureProvider((ref) {
  final r = ref.watch(statsRangeProvider);

  return ref.watch(statsRepositoryProvider).behavior(from: r.from, to: r.to);
});

final sourcesProvider = FutureProvider((ref) {
  final r = ref.watch(statsRangeProvider);

  return ref.watch(statsRepositoryProvider).sources(from: r.from, to: r.to);
});

final searchTermsProvider = FutureProvider((ref) {
  final r = ref.watch(statsRepositoryProvider);
  final range = ref.watch(statsRangeProvider);

  return r.searches(from: range.from, to: range.to, limit: 20);
});

/// Which column the product list is ranked on. Views answers "what are they
/// looking at"; low cart rate answers "what are they looking at and not
/// buying" — the two questions an operator actually asks of this table.
final productSortProvider = StateProvider((_) => BehaviorSort.views);

final productBehaviorProvider = FutureProvider((ref) {
  final repo = ref.watch(statsRepositoryProvider);
  final range = ref.watch(statsRangeProvider);
  final sort = ref.watch(productSortProvider);

  return repo.productBehavior(
    from: range.from,
    to: range.to,
    sort: sort,
    limit: 15,
  );
});

final aiUsageProvider = FutureProvider((ref) {
  final r = ref.watch(statsRangeProvider);

  return ref.watch(statsRepositoryProvider).aiUsage(from: r.from, to: r.to);
});

final abandonedProvider = FutureProvider((ref) {
  final repo = ref.watch(statsRepositoryProvider);
  final range = ref.watch(statsRangeProvider);

  return repo.abandonedCheckouts(from: range.from, to: range.to, pageSize: 15);
});

/// What shoppers did on the storefront, as opposed to what they bought: the
/// funnel and where it leaks, where the visits came from, what they searched
/// for, which products they looked at, and the checkouts they walked away
/// from. Home answers "how is the store doing"; this answers "why".
///
/// Tabs rather than one long scroll. Stacked, the four lists ran to
/// several screens of scrolling and the funnel — the one thing that explains
/// all of them — was off screen by the time an operator reached the numbers
/// it explains. A tab is a phone's version of putting them side by side.
class BehaviorScreen extends ConsumerWidget {
  const BehaviorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;

    return DefaultTabController(
      length: 4,
      child: AppScaffold(
        title: l.customerBehavior,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                children: [
                  // Words, not a second segmented switch: the period below is
                  // one already, and two alike read as one control.
                  TabBar(
                    dividerColor: c.border,
                    indicatorSize: TabBarIndicatorSize.tab,
                    // The theme's own indicator is a filled plate.
                    indicator: UnderlineTabIndicator(
                      borderSide: BorderSide(color: c.text, width: 2),
                    ),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    labelColor: c.text,
                    unselectedLabelColor: c.textMuted,
                    labelStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                    ),
                    tabs: [
                      for (final label in [
                        l.tabOverview,
                        l.tabTraffic,
                        l.tabCatalog,
                        l.tabAi,
                      ])
                        Tab(height: 44, child: SegmentLabel(label)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const RangeChips(),
                ],
              ),
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  _OverviewTab(),
                  _TrafficTab(),
                  _CatalogTab(),
                  _AiTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pull-to-refresh over a tab's own scroll view. Each tab refreshes what it
/// shows: reloading four lists because the operator tugged at one of them is
/// four requests to answer one question.
class _Tab extends StatelessWidget {
  const _Tab({required this.children, required this.onRefresh, this.top = 24});

  final List<Widget> children;
  final Future<void> Function() onRefresh;

  /// 0 for a tab that opens on a [PageSection], which brings its own space.
  final double top;

  @override
  Widget build(BuildContext context) {
    return PullRefresh(
      onRefresh: onRefresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, top, 20, 40),
        children: children,
      ),
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final overview = ref.watch(behaviorOverviewProvider);

    return _Tab(
      onRefresh: () async {
        ref.invalidate(behaviorOverviewProvider);
        await ref.read(behaviorOverviewProvider.future);
      },
      children: [
        AsyncView(
          value: overview,
          onRetry: () => ref.invalidate(behaviorOverviewProvider),
          loading: const _Bones(),
          data: (b) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Visits(behavior: b),
              const SizedBox(height: 28),
              _StatGrid(behavior: b),
              PageSection(
                title: l.funnel,
                child: FunnelBars(behavior: b),
              ),
              if (b.contactClicks > 0)
                PageSection(
                  title: l.contactClicks,
                  child: _ContactChannels(behavior: b),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The shape of a tab before its numbers land: the headline, then a block.
class _Bones extends StatelessWidget {
  const _Bones();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Shimmer(child: SkeletonBar(width: 150, height: 40, radius: 10)),
      SizedBox(height: 28),
      SkeletonBlock(height: 170),
      SizedBox(height: 28),
      SkeletonBlock(height: 96),
    ],
  );
}

class _TrafficTab extends ConsumerWidget {
  const _TrafficTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Tab(
      onRefresh: () async {
        ref.invalidate(sourcesProvider);
        ref.invalidate(searchTermsProvider);
        await ref.read(sourcesProvider.future);
      },
      top: 0,
      children: const [_Sources(), _Searches()],
    );
  }
}

class _CatalogTab extends ConsumerWidget {
  const _CatalogTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Tab(
      onRefresh: () async {
        ref.invalidate(productBehaviorProvider);
        ref.invalidate(abandonedProvider);
        await ref.read(productBehaviorProvider.future);
      },
      top: 0,
      children: const [_Products(), _Abandoned()],
    );
  }
}

/// How many came, and the line of the days they came on. A finger on it reads
/// one day: its visits big, its orders beside the date, so a spike that bought
/// nothing shows.
class _Visits extends StatefulWidget {
  const _Visits({required this.behavior});

  final BehaviorOverview behavior;

  @override
  State<_Visits> createState() => _VisitsState();
}

class _VisitsState extends State<_Visits> {
  FunnelDay? _day;

  @override
  void didUpdateWidget(_Visits old) {
    super.didUpdateWidget(old);

    if (old.behavior != widget.behavior) _day = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;
    final b = widget.behavior;
    final day = _day;
    final muted = TextStyle(fontSize: 14, color: c.textMuted);

    String count(num v) => compactNumber(v, locale: tag);

    Widget key(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: muted.copyWith(fontSize: 12.5)),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            // Kept in place under the picked day: letting go shows it again
            // instead of counting up to it once more.
            Visibility.maintain(
              visible: day == null,
              child: Headline(b.sessions, format: count),
            ),
            if (day != null)
              Text(
                count(day.sessions),
                maxLines: 1,
                style: Headline.style(context, 44),
              ),
          ],
        ),
        if (day != null)
          Text(
            '${MaterialLocalizations.of(context).formatMediumDate(day.day)}'
            '  ·  ${l.funnelPurchased}: ${count(day.purchaseSessions)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          )
        else
          Row(
            children: [
              Text(l.sessions, style: muted),
              const SizedBox(width: 12),
              StatusDot(
                label: '${b.activeNow} ${l.liveNow.toLowerCase()}',
                color: b.activeNow > 0 ? c.success : c.textMuted,
              ),
            ],
          ),
        if (b.days.length > 1) ...[
          const SizedBox(height: 16),
          TrendChart(
            days: [for (final d in b.days) d.day],
            values: [for (final d in b.days) d.sessions],
            second: [for (final d in b.days) d.purchaseSessions],
            onPick: (i) => setState(() => _day = i == null ? null : b.days[i]),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 18,
            runSpacing: 4,
            children: [
              key(c.primary, l.sessions),
              key(c.success, l.funnelPurchased),
            ],
          ),
        ],
      ],
    );
  }
}

/// The four rates behind the funnel, two to a row so the long Georgian labels
/// have a line of their own.
class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.behavior});

  final BehaviorOverview behavior;

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return FigureGrid(perRow: 2, [
      Figure(
        label: l.conversionRate,
        value: behavior.conversionRate,
        format: (v) => '${v.toStringAsFixed(1)}%',
      ),
      Figure(
        label: l.searchesLabel,
        value: behavior.searches,
        format: (v) => compactNumber(v, locale: context.localeTag),
      ),
      Figure(
        label: l.cartAbandonment,
        value: behavior.cartAbandonRate,
        format: (v) => '${v.toStringAsFixed(0)}%',
      ),
      Figure(
        label: l.checkoutAbandonment,
        value: behavior.checkoutAbandonRate,
        format: (v) => '${v.toStringAsFixed(0)}%',
      ),
    ]);
  }
}

/// Viewed → cart → checkout → purchased, each bar relative to total sessions,
/// with the share of the step before that stayed. One colour, because it is
/// one group of people getting smaller; the only other one marks the step that
/// loses the most, which is the one worth fixing.
class FunnelBars extends StatelessWidget {
  const FunnelBars({super.key, required this.behavior});

  final BehaviorOverview behavior;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final total = behavior.sessions == 0 ? 1 : behavior.sessions;

    final steps = [
      (l.sessions, behavior.sessions),
      (l.funnelViewed, behavior.productViewSessions),
      (l.funnelCart, behavior.cartSessions),
      (l.funnelCheckout, behavior.checkoutSessions),
      (l.funnelPurchased, behavior.purchaseSessions),
    ];
    final worst = worstStep([for (final (_, value) in steps) value]);

    return Column(
      children: [
        for (final (i, (label, value)) in steps.indexed)
          Padding(
            padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 18),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, color: c.textSecondary),
                      ),
                    ),
                    if (i > 0 && steps[i - 1].$2 > 0)
                      Text(
                        '${(value / steps[i - 1].$2 * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: i == worst
                              ? FontWeight.w600
                              : FontWeight.w400,
                          fontFeatures: kTabular,
                          color: i == worst ? c.warning : c.textMuted,
                        ),
                      ),
                    const SizedBox(width: 12),
                    CountUp(
                      value,
                      format: (v) =>
                          compactNumber(v, locale: context.localeTag),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ShareBar(value / total),
              ],
            ),
          ),
      ],
    );
  }

  /// The step that keeps the smallest share of the one before it. The first
  /// one that far down wins a tie; null when nobody was lost.
  static int? worstStep(List<num> steps) {
    int? worst;
    var least = 1.0;

    for (var i = 1; i < steps.length; i++) {
      if (steps[i - 1] <= 0) continue;

      final kept = steps[i] / steps[i - 1];

      if (kept < least) {
        least = kept;
        worst = i;
      }
    }

    return worst;
  }
}

class _ContactChannels extends StatelessWidget {
  const _ContactChannels({required this.behavior});

  final BehaviorOverview behavior;

  @override
  Widget build(BuildContext context) {
    final entries = behavior.contactChannels.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (entries.isEmpty) {
      return _Rows([
        _Row(label: context.l.contactClicks, value: behavior.contactClicks),
      ]);
    }

    return _Rows([
      for (final e in entries)
        _Row(label: _channelLabel(e.key), value: e.value),
    ]);
  }

  /// Channel names arrive as the wire's own words (phone, whatsapp, viber…).
  /// They are brand names, so they are capitalised rather than translated.
  static String _channelLabel(String key) =>
      key.isEmpty ? key : key[0].toUpperCase() + key.substring(1);
}

class _Sources extends ConsumerWidget {
  const _Sources();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final tag = context.localeTag;

    return _Section(
      isFirst: true,
      title: l.trafficSources,
      value: ref.watch(sourcesProvider),
      onRetry: () => ref.invalidate(sourcesProvider),
      builder: (rows) => _Rows([
        for (final r in rows.take(8))
          _Row(
            label: r.source.isEmpty ? l.sourceDirect : r.source,
            value: r.sessions,
            sub:
                '${r.conversionRate.toStringAsFixed(1)}% · ${compactNumber(r.purchases, locale: tag)}',
          ),
      ]),
    );
  }
}

class _Searches extends ConsumerWidget {
  const _Searches();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;

    return _Section(
      title: l.searchTerms,
      value: ref.watch(searchTermsProvider),
      onRetry: () => ref.invalidate(searchTermsProvider),
      builder: (terms) => _Rows([
        for (final t in terms)
          _Row(
            label: t.term,
            value: t.searches,
            // A term people search and the catalog cannot answer is a
            // shopping list the store did not know it had.
            sub: t.zeroResultSearches > 0
                ? l.noResultSearches(t.zeroResultSearches.toInt())
                : null,
            subIsWarning: t.zeroResultSearches > 0,
          ),
      ]),
    );
  }
}

class _Products extends ConsumerWidget {
  const _Products();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final tag = context.localeTag;
    final sort = ref.watch(productSortProvider);

    String sortLabel(BehaviorSort s) => switch (s) {
      BehaviorSort.views => l.sortMostViewed,
      BehaviorSort.cart => l.sortMostAddedToCart,
      BehaviorSort.wishlists => l.sortMostWishlisted,
      BehaviorSort.contacts => l.sortMostContacted,
      BehaviorSort.checkouts => l.sortMostCheckouts,
      BehaviorSort.sold => l.sortBestSelling,
      BehaviorSort.lowCartRate => l.sortLowestCartRate,
      BehaviorSort.abandoned => l.sortMostAbandoned,
    };

    return _Section(
      isFirst: true,
      title: l.productInterest,
      trailing: SelectPill<BehaviorSort>(
        title: l.productInterest,
        icon: LucideIcons.arrow_down_wide_narrow,
        // Every sort is a real choice here, none of them "unfiltered".
        active: false,
        value: sort,
        options: [
          for (final s in BehaviorSort.values)
            SelectOption(value: s, label: sortLabel(s)),
        ],
        onChanged: (s) => ref.read(productSortProvider.notifier).state = s,
      ),
      value: ref.watch(productBehaviorProvider),
      onRetry: () => ref.invalidate(productBehaviorProvider),
      builder: (products) => _Rows([
        for (final p in products)
          _Row(
            leading: ProductThumb(
              productId: p.productId,
              path: p.image,
              size: 44,
              zoomable: true,
            ),
            label: p.name,
            value: p.views,
            valueSub: l.viewsLabel,
            sub:
                '${l.cartAdds}: ${compactNumber(p.cartAdds, locale: tag)}'
                '${p.cartRate == null ? '' : ' · ${p.cartRate!.toStringAsFixed(0)}%'}'
                ' · ${l.sold}: ${compactNumber(p.unitsSold, locale: tag)}',
          ),
      ]),
    );
  }
}

class _Abandoned extends ConsumerWidget {
  const _Abandoned();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final tag = context.localeTag;

    String step(String wire) => switch (wire.toLowerCase()) {
      'opened' => l.stepOpened,
      'contact' => l.stepContact,
      'shipping' => l.stepShipping,
      'payment' => l.stepPayment,
      'submitted' => l.stepSubmitted,
      _ => wire,
    };

    return _Section(
      title: l.abandonedCheckouts,
      value: ref.watch(abandonedProvider),
      onRetry: () => ref.invalidate(abandonedProvider),
      isEmpty: (p) => p.data.isEmpty,
      builder: (paged) => _Rows([
        for (final a in paged.data)
          _Row(
            label: a.customerName ?? a.maskedEmail ?? l.guestShopper,
            value: a.value,
            format: (v) =>
                money(v, locale: tag, decimals: a.value % 1 == 0 ? 0 : 2),
            sub:
                '${step(a.stepReached)} · ${shortDate(a.lastActivityAt, locale: tag)}',
          ),
      ]),
    );
  }
}

/// A titled block that handles its own loading, error and empty states — four
/// sections needed the same three branches, and spelling them out four times
/// is how they drift apart.
class _Section<T> extends StatelessWidget {
  const _Section({
    required this.title,
    required this.value,
    required this.builder,
    required this.onRetry,
    this.trailing,
    this.isEmpty,
    this.isFirst = false,
  });

  final String title;
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final Widget? trailing;
  final bool Function(T data)? isEmpty;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final empty =
        value.value != null &&
        (isEmpty?.call(value.value as T) ??
            (value.value is List && (value.value as List).isEmpty));

    if (empty) return const SizedBox.shrink();

    return PageSection(
      title: title,
      isFirst: isFirst,
      trailing: trailing,
      child: value.when(
        skipLoadingOnReload: true,
        loading: () => const SkeletonList(rows: 3, padding: EdgeInsets.zero),
        error: (e, _) => ErrorState(error: e, onRetry: onRetry),
        data: builder,
      ),
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<_Row> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: EmptyState(message: context.l.noResults),
      );
    }

    return Column(
      children: [
        for (final (i, r) in rows.indexed)
          _RowTile(row: r, isLast: i == rows.length - 1),
      ],
    );
  }
}

/// The data for one list line. A record rather than a widget would do, but a
/// class keeps the call sites named at the point they are read.
class _Row {
  const _Row({
    required this.label,
    required this.value,
    this.format,
    this.sub,
    this.valueSub,
    this.leading,
    this.subIsWarning = false,
    this.onTap,
  });

  final String label;
  final num value;

  /// Null writes a plain count.
  final String Function(num value)? format;
  final String? sub;
  final String? valueSub;
  final Widget? leading;
  final bool subIsWarning;

  /// Opens what is behind the number; the line then ends in a chevron.
  final VoidCallback? onTap;
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.row, required this.isLast});

  final _Row row;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    final tile = Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          if (row.leading != null) ...[row.leading!, const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15.5, color: c.text),
                ),
                if (row.sub case final sub?) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: row.subIsWarning ? c.warning : c.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CountUp(
                row.value,
                format:
                    row.format ??
                    (v) => compactNumber(v, locale: context.localeTag),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                ),
              ),
              if (row.valueSub case final s?)
                Text(s, style: TextStyle(fontSize: 12.5, color: c.textMuted)),
            ],
          ),
          if (row.onTap != null) ...[
            const SizedBox(width: 6),
            Icon(LucideIcons.chevron_right, size: 20, color: c.textDisabled),
          ],
        ],
      ),
    );

    return row.onTap == null ? tile : InkWell(onTap: row.onTap, child: tile);
  }
}

/// The storefront AI, as the one comparison that decides whether it is worth
/// anything — did the visits that used it buy more often than the rest — with
/// the evidence under it: which surfaces got used, what shoppers asked, what
/// the AI found nothing for, and what the recovery message did.
class _AiTab extends ConsumerWidget {
  const _AiTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final tag = context.localeTag;
    final report = ref.watch(aiUsageProvider);

    String featureLabel(String wire) => switch (wire.toLowerCase()) {
      'chat' => l.aiFeatureChat,
      'search' => l.aiFeatureSearch,
      'highlights' => l.aiFeatureHighlights,
      'recommendations' => l.aiFeatureRecommendations,
      'compare' => l.aiFeatureCompare,
      'cart_recovery' => l.aiFeatureCartRecovery,
      _ => wire,
    };

    void openChats([String search = '']) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AiConversationsScreen(search: search)),
    );

    return _Tab(
      onRefresh: () async {
        ref.invalidate(aiUsageProvider);
        await ref.read(aiUsageProvider.future);
      },
      children: [
        AsyncView(
          value: report,
          onRetry: () => ref.invalidate(aiUsageProvider),
          loading: const _Bones(),
          data: (r) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The whole point of the tab: the two conversion rates side by
              // side. One number on its own says nothing about whether the AI
              // earned its keep.
              _Versus(
                label: l.aiConversion,
                rate: r.aiConversionRate,
                otherLabel: l.nonAiConversion,
                other: r.otherConversionRate,
              ),
              const SizedBox(height: 28),
              FigureGrid(perRow: 2, [
                Figure(
                  label: l.aiVisits,
                  value: r.aiSessions,
                  format: (v) => compactNumber(v, locale: tag),
                ),
                Figure(
                  label: l.aiShare,
                  value: r.aiShare,
                  format: (v) => '${v.toStringAsFixed(0)}%',
                ),
                Figure(
                  label: l.aiCarts,
                  value: r.aiCartSessions,
                  format: (v) => compactNumber(v, locale: tag),
                ),
                Figure(
                  label: l.aiFailures,
                  value: r.failures,
                  format: (v) => compactNumber(v, locale: tag),
                  color: r.failures > 0 ? c.warning : null,
                ),
              ]),
              if (r.features.isNotEmpty)
                PageSection(
                  title: l.aiFeatures,
                  child: _Rows([
                    for (final f in r.features)
                      _Row(
                        label: featureLabel(f.feature),
                        value: f.uses,
                        valueSub: l.aiUses,
                        sub:
                            '${l.sessions}: ${compactNumber(f.sessions, locale: tag)}'
                            ' · ${f.conversionRate.toStringAsFixed(0)}%'
                            '${f.failures > 0 ? ' · ${l.aiFailures}: ${f.failures}' : ''}',
                        subIsWarning: f.failures > 0,
                        onTap: f.feature.toLowerCase() == 'chat'
                            ? openChats
                            : null,
                      ),
                  ]),
                ),
              if (r.questions.isNotEmpty)
                PageSection(
                  title: l.aiQuestions,
                  child: _Rows([
                    for (final q in r.questions.take(15))
                      _Row(
                        label: q.text,
                        value: q.times,
                        // Asked and answered without a product is either a
                        // catalog gap or a question the shop should answer on
                        // a page instead.
                        sub: q.answeredWithProducts < q.times
                            ? l.aiAnsweredWithoutProducts(
                                (q.times - q.answeredWithProducts).toInt(),
                              )
                            : null,
                        subIsWarning: q.answeredWithProducts < q.times,
                        onTap: () => openChats(q.text),
                      ),
                  ]),
                ),
              if (r.searches.isNotEmpty)
                PageSection(
                  title: l.aiSearches,
                  child: _Rows([
                    for (final s in r.searches.take(15))
                      _Row(
                        label: s.term,
                        value: s.searches,
                        sub: s.zeroAiHits > 0
                            ? l.aiZeroHits(s.zeroAiHits.toInt())
                            : null,
                        subIsWarning: s.zeroAiHits > 0,
                      ),
                  ]),
                ),
              if (!r.cartRecovery.isEmpty)
                PageSection(
                  title: l.aiCartRecovery,
                  child: _Rows([
                    _Row(label: l.aiRecoveryShown, value: r.cartRecovery.shown),
                    _Row(
                      label: l.aiRecoveryContinued,
                      value: r.cartRecovery.continued,
                    ),
                    _Row(
                      label: l.aiRecoveryOrders,
                      value: r.cartRecovery.orderSessions,
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Two rates against each other, as numbers and as bars on one scale.
class _Versus extends StatelessWidget {
  const _Versus({
    required this.label,
    required this.rate,
    required this.otherLabel,
    required this.other,
  });

  final String label;
  final num rate;
  final String otherLabel;
  final num other;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final top = rate > other ? rate : other;

    Widget side(String label, num value, double size, Color bar) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Headline(value, format: (v) => '${v.toStringAsFixed(1)}%', size: size),
        Text(label, style: TextStyle(fontSize: 14, color: c.textMuted)),
        const SizedBox(height: 8),
        ShareBar(top == 0 ? 0 : value / top, color: bar),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        side(label, rate, 44, c.primary),
        const SizedBox(height: 20),
        side(otherLabel, other, 28, c.textMuted),
      ],
    );
  }
}
