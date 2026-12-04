import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:komero_mobile/src/core/net/api_client.dart';
import 'package:komero_mobile/src/core/net/response_cache.dart';
import 'package:komero_mobile/src/core/session.dart';

/// The cached GET is what makes a screen paint in its first frame: it answers
/// once from the last response and once from the network. These are the three
/// behaviours every cached screen depends on.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(ResponseCache.clear);

  group('cache keys', () {
    test('scope by store, so one store never answers for another', () {
      expect(
        ResponseCache.keyFor('wonder.ge', 'Product/get-all-products', null),
        isNot(ResponseCache.keyFor('bazari.ge', 'Product/get-all-products', null)),
      );
    });

    test('do not depend on the order the query was written in', () {
      expect(
        ResponseCache.keyFor('wonder.ge', 'p', {'page': 1, 'pageSize': 50}),
        ResponseCache.keyFor('wonder.ge', 'p', {'pageSize': 50, 'page': 1}),
      );
    });
  });

  group('KomeroApi.cached', () {
    late ProviderContainer container;
    late KomeroApi api;
    late _FakeAdapter adapter;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);

      api = KomeroApi(container.read(sessionProvider.notifier));
      adapter = _FakeAdapter();
      api.dio.httpClientAdapter = adapter;
    });

    test('answers once with no copy on disk, twice with one', () async {
      adapter.body = {'revenueToday': 10};

      expect(
        await api.cached<Map<String, dynamic>>('api/statistics/summary').toList(),
        [
          {'revenueToday': 10},
        ],
      );

      adapter.body = {'revenueToday': 25};

      expect(
        await api.cached<Map<String, dynamic>>('api/statistics/summary').toList(),
        [
          // The first frame gets yesterday's figure…
          {'revenueToday': 10},
          // …and the screen updates when the network answers.
          {'revenueToday': 25},
        ],
        reason: 'cached first, then fresh',
      );
    });

    test('keeps the cached copy when the refresh fails', () async {
      adapter.body = {'revenueToday': 10};

      await api.cached<Map<String, dynamic>>('api/statistics/summary').toList();

      adapter.status = 500;

      expect(
        await api.cached<Map<String, dynamic>>('api/statistics/summary').toList(),
        [
          {'revenueToday': 10},
        ],
        reason: 'one bar of signal must not blank a screen that has an answer',
      );
    });

    test('throws when the request fails and nothing is cached', () async {
      adapter.status = 500;

      expect(
        api.cached<Map<String, dynamic>>('api/statistics/summary').toList(),
        throwsA(isA<ApiException>()),
      );
    });
  });
}

class _FakeAdapter implements HttpClientAdapter {
  Object body = const <String, dynamic>{};
  int status = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
