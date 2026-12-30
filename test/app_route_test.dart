import 'package:flutter_test/flutter_test.dart';
import 'package:komero_mobile/src/core/home_widgets.dart';
import 'package:komero_mobile/src/features/shell/app_route.dart';
import 'package:komero_mobile/src/models/order.dart';

AppRoute? parse(String url) => AppRoute.parse(Uri.parse(url));

void main() {
  test('every screen a widget can name comes back from its own link', () {
    for (final screen in AppScreen.values) {
      final id = screen.needsId ? 'a1b2-c3' : null;
      final route = parse(AppRoute(screen, id: id, store: 'wonder.ge').url);

      expect(route?.screen, screen);
      expect(route?.id, id);
      expect(route?.store, 'wonder.ge');
    }
  });

  test('anything else is not a route', () {
    for (final url in [
      'komero://pair?h=wonder.ge&c=abc',
      'https://www.komero.ge/open/orders',
      'komero://open',
      'komero://open/nowhere',
      'komero://open/order', // which one?
      'komero://open/orders/12',
      'komero://open/order/..%2F..%2Fusers',
    ]) {
      expect(parse(url), isNull, reason: url);
    }
  });

  test('an order is followed until it is over', () {
    expect(orderStep(OrderStatus.pending), 0);
    expect(orderStep(OrderStatus.shipped), 3);
    expect(orderStep(OrderStatus.delivered), isNull);
    expect(orderStep(OrderStatus.cancelled), isNull);
  });
}
