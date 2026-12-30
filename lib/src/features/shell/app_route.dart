import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/perm.dart';

/// Where a widget, a Control Center button or a live activity asked to go.
/// The names are the native side's too (`ios/KomeroWidgets/Config.swift`).
enum AppScreen {
  home('home', null),
  orders('orders', Perm.ordersView),
  pending('pending', Perm.ordersView),
  order('order', Perm.ordersView),
  inventory('inventory', Perm.inventoryView),
  lowStock('low-stock', Perm.inventoryView),
  outOfStock('out-of-stock', Perm.inventoryView),
  products('products', Perm.productsView),
  scanner('scanner', Perm.inventoryView),
  search('search', null),
  counts('counts', Perm.inventoryCount),
  count('count', Perm.inventoryCount),
  transfers('transfers', Perm.inventoryTransfer),
  visitors('visitors', Perm.behaviorView);

  const AppScreen(this.path, this.permission);

  final String path;
  final String? permission;

  bool get needsId => this == order || this == count;
}

@immutable
class AppRoute {
  const AppRoute(this.screen, {this.id, this.store});

  final AppScreen screen;
  final String? id;

  /// The store the widget showed, when it was not left on the open one.
  final String? store;

  /// `komero://open/order/<id>?store=<domain>`. Any web page can open a link
  /// like this, so it only ever navigates, and only to a name listed above.
  static AppRoute? parse(Uri uri) {
    if (uri.scheme != 'komero' || uri.host != 'open') return null;

    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();

    if (parts.isEmpty || parts.length > 2) return null;

    final screen = AppScreen.values
        .where((s) => s.path == parts.first)
        .firstOrNull;
    final id = parts.length == 2 ? parts[1] : null;

    if (screen == null || screen.needsId != (id != null)) return null;
    // It ends up inside a request path.
    if (id != null && !RegExp(r'^[A-Za-z0-9-]+$').hasMatch(id)) return null;

    final store = uri.queryParameters['store'];

    return AppRoute(
      screen,
      id: id,
      store: store == null || store.isEmpty ? null : store,
    );
  }

  String get url => Uri(
    scheme: 'komero',
    host: 'open',
    pathSegments: [screen.path, ?id],
    queryParameters: store == null ? null : {'store': store},
  ).toString();
}

/// Set above the app lock, consumed once by the shell under it: a link must
/// not open a screen over a locked phone, nor be lost because of the lock.
class PendingRoute extends Notifier<AppRoute?> {
  @override
  AppRoute? build() => null;

  void set(AppRoute? route) => state = route;
}

final pendingRouteProvider = NotifierProvider<PendingRoute, AppRoute?>(
  PendingRoute.new,
);
