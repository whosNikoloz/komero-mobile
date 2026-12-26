import 'package:flutter/material.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../models/order.dart' show Paged;
import '../../widgets/common.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/press.dart';
import '../shell/app_shell.dart' show kNavClearance;

/// A `{ items, total, page, pageSize }` list with pull-to-refresh and a
/// next page that loads as the end comes into view.
///
/// The ledger and the transfer history are both long, both paged and both read
/// the same way, so they share this rather than each keeping its own page
/// counter. Give it a new [Key] (the filters, usually) to start over at page 1.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.fetch,
    this.firstLive,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon,
    this.separator,
    this.countLabel,
  });

  final Future<Paged<T>> Function(int page) fetch;

  /// The first page as the last visit left it, then as it is now. Null waits
  /// for [fetch], for a list where an old number would mislead.
  final Stream<Paged<T>> Function()? firstLive;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyMessage;
  final IconData? emptyIcon;

  /// Null draws nothing between rows — for rows that carry their own card.
  final Widget Function(BuildContext context)? separator;

  /// The line under the last row; null counts products.
  final String Function(int total)? countLabel;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  final _items = <T>[];

  int _page = 0;
  int _total = 0;
  bool _loading = true;
  bool _more = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Goes up with every load: a slow answer never lands on a newer one.
  int _asked = 0;

  /// The rows stay on screen until the new ones are here, so a pull does not
  /// blank the list.
  Future<void> _load({bool reset = false}) async {
    final asked = ++_asked;
    final first = reset || _page == 0;
    bool stale() => !mounted || asked != _asked;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final live = widget.firstLive;
      final pages = first && live != null
          ? live()
          : Stream.fromFuture(widget.fetch(first ? 1 : _page + 1));

      await for (final page in pages) {
        if (stale()) return;

        setState(() {
          if (first) _items.clear();
          _items.addAll(page.data);
          _page = page.page;
          _total = page.total;
          _more = page.hasMore;
        });
      }
    } on ApiException catch (e) {
      if (stale()) return;

      // 404 on a list is "nothing matches that" — an empty branch, a filter
      // with no rows — not a failure to show an operator a red page over.
      setState(() {
        if (e.status != 404) {
          _error = e;
        } else if (first) {
          _items.clear();
        }
      });

      // The old rows are still there; without a word they would pass for new.
      if (reset && _error != null && _items.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (!stale()) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    // The bones dissolve into the rows, as in AsyncView.
    duration: const Duration(milliseconds: 220),
    child: KeyedSubtree(
      key: ValueKey(_loading && _items.isEmpty),
      child: _content(context),
    ),
  );

  Widget _content(BuildContext context) {
    final l = context.l;

    if (_loading && _items.isEmpty) {
      return const SkeletonList(hasThumb: false);
    }

    if (_error case final error? when _items.isEmpty) {
      return ErrorState(error: error, onRetry: () => _load(reset: true));
    }

    if (_items.isEmpty) {
      return PullRefresh(
        onRefresh: () => _load(reset: true),
        // A scroll view, so an empty list can still be pulled to refresh.
        child: ListView(
          children: [
            SizedBox(
              height: 320,
              child: EmptyState(
                message: widget.emptyMessage,
                icon: widget.emptyIcon,
              ),
            ),
          ],
        ),
      );
    }

    return PullRefresh(
      onRefresh: () => _load(reset: true),
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: kNavClearance),
        // One extra row: the next page on its way, or the "that is all" count.
        itemCount: _items.length + 1,
        separatorBuilder: (context, i) =>
            i >= _items.length - 1 || widget.separator == null
            ? const SizedBox.shrink()
            : widget.separator!(context),
        itemBuilder: (context, i) {
          if (i < _items.length) return widget.itemBuilder(context, _items[i]);

          if (!_more) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  (widget.countLabel ?? l.resultCount)(_total),
                  style: TextStyle(fontSize: 13, color: context.c.textMuted),
                ),
              ),
            );
          }

          // Built only when the end is near, which is when the next page is
          // wanted. The button is for asking again after a failure.
          if (!_loading && _error == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_loading && _error == null && _more) _load();
            });
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: _error == null
                ? const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : OutlinedButton(onPressed: _load, child: Text(l.loadMore)),
          );
        },
      ),
    );
  }
}
