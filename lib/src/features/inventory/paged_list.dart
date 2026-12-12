import 'package:flutter/material.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../models/order.dart' show Paged;
import '../../widgets/common.dart';
import '../../widgets/skeleton.dart';
import '../shell/app_shell.dart' show kNavClearance;

/// A `{ items, total, page, pageSize }` list with pull-to-refresh and a
/// load-more button at the end.
///
/// The ledger and the transfer history are both long, both paged and both read
/// the same way, so they share this rather than each keeping its own page
/// counter. Give it a new [Key] (the filters, usually) to start over at page 1.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon,
    this.separator,
  });

  final Future<Paged<T>> Function(int page) fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyMessage;
  final IconData? emptyIcon;

  /// Null draws nothing between rows — for rows that carry their own card.
  final Widget Function(BuildContext context)? separator;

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

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _items.clear();
        _page = 0;
        _error = null;
      });
    }

    setState(() => _loading = true);

    try {
      final page = await widget.fetch(_page + 1);

      if (!mounted) return;

      setState(() {
        _items.addAll(page.data);
        _page = page.page;
        _total = page.total;
        _more = page.hasMore;
        _error = null;
      });
    } on ApiException catch (e) {
      // 404 on a list is "nothing matches that" — an empty branch, a filter
      // with no rows — not a failure to show an operator a red page over.
      if (mounted) setState(() => _error = e.status == 404 ? null : e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    if (_loading && _items.isEmpty) {
      return const SkeletonList(hasThumb: false);
    }

    if (_error case final error? when _items.isEmpty) {
      return ErrorState(error: error, onRetry: () => _load(reset: true));
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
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

    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: kNavClearance),
        // One extra row: the load-more button, or the "that is all" count.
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
                  l.resultCount(_total),
                  style: TextStyle(fontSize: 12, color: context.c.textMuted),
                ),
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: OutlinedButton(
              onPressed: _loading ? null : _load,
              child: _loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l.loadMore),
            ),
          );
        },
      ),
    );
  }
}
