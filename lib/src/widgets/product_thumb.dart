import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/net/api_client.dart';
import '../data/repositories.dart';
import 'common.dart';

/// The first stock photo of products that have no web image, for every list
/// that draws one: a warehouse-only product is then still told apart by eye.
///
/// Asked for only when a thumbnail without a web image is built, and all the
/// ones built together go in one request. Every answer is kept for the
/// session, "none" included, so scrolling back and forth asks nothing.
class StockCoverLoader {
  StockCoverLoader(this._repo, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final StockPhotoRepository _repo;
  final DateTime Function() _now;

  /// Past this, the oldest answers go: a long session of scrolling should not
  /// keep growing.
  static const _keep = 3000;

  /// A failed lookup is not asked again sooner than this, however often the
  /// list redraws.
  static const _backOff = Duration(seconds: 30);

  final _covers = <String, ValueNotifier<String?>>{};
  final _answered = <String>{};
  final _pending = <String>{};
  final _failedAt = <String, DateTime>{};
  bool _asking = false;

  /// Not allowed to see stock photos: nothing more is asked.
  bool _off = false;

  /// The cover of [productId]: null until it is known, and when there is none.
  ValueListenable<String?> cover(String productId) {
    final cover = _covers.remove(productId) ?? ValueNotifier<String?>(null);

    // Last used last, so the oldest go first.
    _covers[productId] = cover;
    _want(productId);

    if (_covers.length > _keep) _trim();

    return cover;
  }

  /// Its stock photos changed: asked again.
  void forget(String productId) {
    _answered.remove(productId);
    _failedAt.remove(productId);

    if (_covers.containsKey(productId)) _want(productId);
  }

  void _want(String id) {
    if (_off || _answered.contains(id)) return;

    final failed = _failedAt[id];

    if (failed != null && _now().difference(failed) < _backOff) return;

    _pending.add(id);

    // Every thumbnail of the frame is built before this runs: one request.
    if (!_asking) {
      _asking = true;
      scheduleMicrotask(_ask);
    }
  }

  void _trim() {
    for (final id in _covers.keys.take(_covers.length - _keep).toList()) {
      _covers.remove(id);
      _answered.remove(id);
      _failedAt.remove(id);
    }
  }

  Future<void> _ask() async {
    _asking = false;

    final ids = _pending.toList();

    _pending.clear();
    _answered.addAll(ids);

    // The endpoint takes 500 at most.
    for (var at = 0; at < ids.length && !_off; at += 500) {
      final part = ids.sublist(at, (at + 500).clamp(0, ids.length));

      try {
        final answer = await _repo.byProducts(part);
        // A GUID can come back in the other case than it was sent.
        final found = {
          for (final MapEntry(:key, :value) in answer.entries)
            key.toLowerCase(): value,
        };

        for (final id in part) {
          final url = found[id.toLowerCase()]
              ?.map((p) => p.url.trim())
              .firstWhere((u) => u.isNotEmpty, orElse: () => '');

          _failedAt.remove(id);
          _covers[id]?.value = url == null || url.isEmpty ? null : url;
        }
      } on ApiException catch (e) {
        debugPrint('stock covers: ${e.status} ${e.message}');

        if (e.status == 401 || e.status == 403) {
          _off = true;
        } else {
          _failed(part);
        }
      } catch (e) {
        debugPrint('stock covers: $e');
        _failed(part);
      }
    }
  }

  /// No signal: asked again when next drawn, once [_backOff] has gone by.
  void _failed(List<String> ids) {
    final at = _now();

    _answered.removeAll(ids);

    for (final id in ids) {
      _failedAt[id] = at;
    }
  }
}

final stockCoverLoaderProvider = Provider<StockCoverLoader>((ref) {
  return StockCoverLoader(ref.watch(stockPhotoRepositoryProvider));
});

/// A product's thumbnail: its web image, or else its first stock photo.
class ProductThumb extends ConsumerWidget {
  const ProductThumb({
    super.key,
    required this.productId,
    required this.path,
    this.size = 48,
    this.icon,
    this.zoomable = false,
  });

  /// Null where the product is not known (a deleted one on an old order).
  final String? productId;
  final String? path;
  final double size;
  final IconData? icon;
  final bool zoomable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = productId;

    Widget thumb(String? p, {WidgetBuilder? onFail}) => EntityThumb(
      path: p,
      size: size,
      icon: icon,
      zoomable: zoomable,
      onFail: onFail,
    );

    if (id == null || id.isEmpty) return thumb(path);

    Widget stock(BuildContext _) => ValueListenableBuilder<String?>(
      valueListenable: ref.read(stockCoverLoaderProvider).cover(id),
      builder: (_, cover, _) => thumb(cover),
    );

    // A web image that will not load is as good as none.
    if ((path ?? '').trim().isNotEmpty) return thumb(path, onFail: stock);

    return stock(context);
  }
}
