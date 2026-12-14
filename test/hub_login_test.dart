import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/session.dart';
import 'package:komero_mobile/src/data/repositories.dart';

/// Answers every request from [replies], recording what was sent.
class _Fake implements HttpClientAdapter {
  _Fake(this.replies);

  final Map<String, Object> replies;
  final sent = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, _, _) async {
    sent.add(options);

    return ResponseBody.fromString(
      '${replies[options.path]}'.replaceAll("'", '"'),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('domain is not normalized away by StoreRow', () {
    final row = StoreRow.fromJson({'name': 'Wonder', 'domain': 'https://Wonder.GE/'});

    expect(row.domain, 'wonder.ge');
    expect(row.displayName, 'Wonder');
    expect(StoreRow.fromJson({'domain': 'a.ge'}).displayName, 'a.ge');
  });

  test('sign-in is platform-level and never carries the old store header', () async {
    final container = ProviderContainer();

    addTearDown(container.dispose);

    // A session left over from the last store, the case that used to leak.
    // Set after the restore has landed, so it is not overwritten by it.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await container.read(sessionProvider.notifier).setDomain('old.ge');
    expect(container.read(sessionProvider).domain, 'old.ge');

    final api = container.read(apiProvider);
    final fake = _Fake({
      'User/login': "{'token': 't', 'email': 'a@b.c'}",
      'Tenant': "[{'name': 'Wonder', 'domain': 'wonder.ge'}, {'domain': ''}]",
    });

    api.dio.httpClientAdapter = fake;

    final auth = AuthRepository(api);
    final login = await auth.login(email: 'a@b.c', password: 'p');
    final stores = await auth.myStores(token: login.token);

    expect(login.token, 't');
    // The blank-domain row is dropped: it is not a store anyone can open.
    expect([for (final s in stores) s.domain], ['wonder.ge']);

    for (final req in fake.sent) {
      expect(req.headers['MAIN'], '1', reason: req.path);
      expect(req.headers.containsKey('X-Client-Domain'), isFalse, reason: req.path);
    }
    expect(fake.sent.last.headers['Authorization'], 'Bearer t');
  });
}
