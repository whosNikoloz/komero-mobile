import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/order.dart';
import 'net/api_client.dart';
import 'prefs.dart';
import 'session.dart';

/// Home Screen widgets, Control Center / Quick Settings buttons and live
/// activities.
///
/// The widgets are native programs that ask the API themselves, so this side
/// only hands over who is signed in and asks for a redraw. On iOS they are in
/// `ios/KomeroWidgets` (bridge: `ios/Runner/WidgetBridge.swift`), on Android in
/// the Kotlin package `widgets`. What one shows, the other shows too.
abstract final class HomeWidgets {
  static const _channel = MethodChannel('komero/widgets');

  static bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    if (!_supported) return null;

    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null; // a test, or an old native build under a new Dart one
    } on PlatformException catch (e) {
      debugPrint('[widgets] $method: ${e.message}');

      return null;
    }
  }

  static Future<void> sync({
    required String token,
    required String domain,
    required String? locale,
    required int lowStock,
  }) => _call<void>('sync', {
    'token': token,
    'domain': domain,
    'api': kApiBaseUrl,
    'locale': ?locale,
    'lowStock': lowStock,
  });

  /// Signed out: the widgets lose the token and every number they kept.
  static Future<void> clear() => _call<void>('clear');

  static Future<void> reload() => _call<void>('reload');

  /// The screen a Control Center button asked for, once.
  static Future<String?> takeRoute() => _call<String>('takeRoute');

  /// Called when such a button was pressed with the app already running.
  static void onRoute(VoidCallback callback) {
    if (!_supported) return;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'routeReady') callback();
    });
  }
}

/// Keeps the widgets on the same session, language and low-stock line as the
/// app. Watched once, above the app lock.
final homeWidgetSyncProvider = Provider<void>((ref) {
  final session = ref.watch(sessionProvider);
  final prefs = ref.watch(prefsProvider);

  // Not known yet is not signed out.
  if (!session.restored) return;

  if (session.isAuthenticated) {
    HomeWidgets.sync(
      token: session.token!,
      domain: session.domain!,
      locale: prefs.localeCode,
      lowStock: prefs.lowStock,
    );
  } else {
    HomeWidgets.clear();
  }
});

/// A stock count or an order kept on the Lock Screen: in the Dynamic Island on
/// iOS, a Live Update (Android 16+) or an ongoing notification on Android. Moves only while this app runs: nothing pushes to it from the
/// server, which is why it shows the time of its last update.
abstract final class LiveActivity {
  static String countId(String id) => 'count:$id';
  static String orderId(String id) => 'order:$id';

  static Future<bool> get supported async =>
      await HomeWidgets._call<bool>('liveSupported') ?? false;

  /// Ids of the ones on screen now.
  static Future<List<String>> running() async =>
      (await HomeWidgets._call<List<Object?>>('liveIds'))?.cast<String>() ??
      const [];

  /// False when the operator has live activities switched off.
  static Future<bool> start(
    String id, {
    required String kind,
    required String title,
    required String url,
    required LiveState state,
  }) async =>
      await HomeWidgets._call<bool>('liveStart', {
        'id': id,
        'kind': kind,
        'title': title,
        'url': url,
        ...state._wire,
      }) ??
      false;

  /// Nothing happens when it is not running: one the operator swiped away
  /// must not come back by itself.
  static Future<void> update(String id, LiveState state) =>
      HomeWidgets._call<bool>('liveUpdate', {'id': id, ...state._wire});

  static Future<void> end(String id, [LiveState? last]) =>
      HomeWidgets._call<bool>('liveEnd', {'id': id, ...?last?._wire});
}

@immutable
class LiveState {
  const LiveState({
    required this.headline,
    this.detail = '',
    required this.done,
    required this.total,
  });

  final String headline;
  final String detail;
  final int done;
  final int total;

  Map<String, Object?> get _wire => {
    'headline': headline,
    'detail': detail,
    'done': done,
    'total': total,
  };
}

/// How far along an order is, out of [kOrderSteps]. Null once it is over:
/// there is nothing left to follow.
int? orderStep(OrderStatus status) => switch (status) {
  OrderStatus.pending => 0,
  OrderStatus.paid => 1,
  OrderStatus.processing => 2,
  OrderStatus.shipped => 3,
  OrderStatus.delivered || OrderStatus.cancelled || OrderStatus.refunded => null,
};

const kOrderSteps = 4;

/// Moves a followed order to [status], or closes it when that is the end.
Future<void> syncFollowedOrder(
  String orderId,
  OrderStatus status, {
  required String label,
}) {
  final id = LiveActivity.orderId(orderId);
  final step = orderStep(status);
  final state = LiveState(
    headline: label,
    done: step ?? (status == OrderStatus.delivered ? kOrderSteps : 0),
    total: kOrderSteps,
  );

  return step == null
      ? LiveActivity.end(id, state)
      : LiveActivity.update(id, state);
}
