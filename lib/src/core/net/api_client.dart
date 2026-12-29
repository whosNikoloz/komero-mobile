import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session.dart';
import 'offline_queue.dart';
import 'response_cache.dart';

/// Default backend. Overridable at build time:
/// `flutter run --dart-define=KOMERO_API_URL=https://api.komero.ge/`
const kApiBaseUrl = String.fromEnvironment(
  'KOMERO_API_URL',
  defaultValue: 'https://api.komero.ge/',
);

/// Thrown for every non-2xx answer, carrying the backend's unified error shape
/// (`{ statusCode, errorCode, message, traceId, details }`). Guarded admin
/// writes under `api/admin/*` answer `{ code, message, next }` instead — same
/// two fields under different names, plus a hint to show under the message.
class ApiException implements Exception {
  ApiException(this.status, this.message, {
    this.errorCode,
    this.details,
    this.next,
    this.retryAfter,
  });

  final int status;
  final String message;
  final String? errorCode;
  final Object? details;

  /// The server's hint for what to do next; show it under [message].
  final String? next;

  /// How long the server asked to be left alone (429, 503).
  final Duration? retryAfter;

  bool get isAuth => status == 401 || errorCode == 'auth_required';
  bool get isTenantUnresolved => errorCode == 'tenant_not_resolved';
  bool get isForbidden => status == 403 || errorCode == 'permission_denied';

  @override
  String toString() => message;
}

/// Thrown when a write could not be sent and was parked in [OfflineQueue]
/// instead. Not a failure: the operator's work is kept and will go out on its
/// own. Screens catch this specifically and say so, rather than showing it as
/// an error the way they show a real one.
class WriteQueued extends ApiException {
  WriteQueued() : super(0, 'queued');
}

/// Tells the API this is the app, so it checks the App list of the operator's
/// permission template and not the web admin's.
const kAppHeader = {'X-Komero-Client': 'app'};

/// The two headers every Komero admin request needs:
///   `Authorization: Bearer <jwt>`    — who you are   (POST /User/login)
///   `X-Client-Domain: <store host>`  — which store   (resolves the tenant DB)
///
/// The JWT is tenant-agnostic; the domain header is what picks the store. Same
/// token + different domain = different store.
class KomeroApi {
  KomeroApi(this._session)
      : dio = Dio(
          BaseOptions(
            baseUrl: kApiBaseUrl,
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 30),
            // We own error mapping, so never let Dio throw on status alone.
            validateStatus: (_) => true,
            headers: {'Accept': 'application/json', ...kAppHeader},
          ),
        ) {
    // A big page is taken apart on another isolate, so a list that lands while
    // the finger is scrolling does not drop frames. Dio does it in place.
    dio.transformer = FusedTransformer(contentLengthIsolateThreshold: 50 * 1024);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final domain = _session.domain;
          final token = _session.token;

          // Only when the caller has not named one: a write replayed out of
          // the offline queue carries the store it was made for, which may no
          // longer be the store on screen.
          //
          // `MAIN: 1` is a platform-level call (sign-in, the account's store
          // list) — it has no tenant, and sending both headers answers 500.
          if (domain != null && options.headers['MAIN'] != '1') {
            options.headers.putIfAbsent('X-Client-Domain', () => domain);
          }
          // Same rule as the domain: a caller that named its own token wins.
          // The login screen checks /User/me with the token it just got,
          // before that token is on the session.
          if (token != null) {
            options.headers.putIfAbsent('Authorization', () => 'Bearer $token');
          }

          handler.next(options);
        },
        onError: (error, handler) {
          if (_unreachable(error)) offline.value = true;
          handler.next(error);
        },
        onResponse: (response, handler) {
          offline.value = false;
          // Operator JWTs have no refresh token — a 401 means re-login, so drop
          // the session here rather than letting every screen handle it.
          final code = response.statusCode ?? 0;
          if (kDebugMode && code >= 400 && code != 401) {
            final body = '${response.data}';
            debugPrint('[authdbg] $code ${response.requestOptions.method} ${response.requestOptions.path} ${response.requestOptions.queryParameters} domain=${response.requestOptions.headers['X-Client-Domain']} body=${body.length > 300 ? body.substring(0, 300) : body}');
          }
          if (kDebugMode && response.statusCode == 401) {
            debugPrint('[authdbg] 401 ${response.requestOptions.method} ${response.requestOptions.path} sessionToken=${_session.token != null} sentAuth=${response.requestOptions.headers['Authorization'] != null} body=${response.data}');
          }
          if (response.statusCode == 401 && _session.token != null) {
            _session.onUnauthorized();
          }
          handler.next(response);
        },
      ),
    );
  }

  final Dio dio;
  final SessionController _session;

  /// Whether the last request could not reach the server at all. Any answer,
  /// an error included, is a connection.
  static final offline = ValueNotifier<bool>(false);

  static bool _unreachable(DioException e) =>
      e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout;

  /// Asks for the server and nothing of it, to notice the signal coming back.
  /// Without the session: a 401 here must not sign anybody out.
  static Future<void> ping() async {
    try {
      await Dio(
        BaseOptions(
          baseUrl: kApiBaseUrl,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          validateStatus: (_) => true,
        ),
      ).head<void>('');
      offline.value = false;
    } catch (_) {
      // Still nothing; the next one asks again.
    }
  }

  /// `MAIN: 0` marks an endpoint that reads the per-tenant database
  /// (`/tenant/config/*`). `MAIN: 1` is platform-level only. Sending the wrong
  /// one answers 500 with a ConnectionString error, so it is explicit per call.
  static Map<String, String> mainHeader(int value) => {'MAIN': '$value'};

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) =>
      _send<T>(() => dio.get(path, queryParameters: query, options: Options(headers: headers)));

  /// A GET that answers twice: once with the copy left on disk by the last
  /// call (immediately, if there is one) and once with the network's, which
  /// replaces it and becomes the new copy.
  ///
  /// This is what makes a screen paint in the first frame instead of after a
  /// round trip. Use it for anything an operator reads; never for a write, or
  /// for a number that being a second stale would make wrong (a payment, a
  /// refund, a confirmation token).
  ///
  /// A failed refresh with a copy on disk is not an error — the screen keeps
  /// what it is showing, which is what an operator in a stockroom with one bar
  /// of signal needs. With nothing cached it throws like any other request.
  Stream<T> cached<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async* {
    final key = ResponseCache.keyFor(_session.domain, path, query);
    final hit = await ResponseCache.read(key);

    if (hit is T) yield hit;

    try {
      final fresh = await get<T>(path, query: query, headers: headers);

      if (fresh is Object) ResponseCache.write(key, fresh);

      yield fresh;
    } catch (_) {
      if (hit is! T) rethrow;
    }
  }

  /// A GET that answers with the copy on disk only when the server cannot be
  /// reached. Unlike [cachedOnce], a refusal (404, 403) is still a refusal.
  Future<T> getOrCached<T>(String path, {Map<String, dynamic>? query}) async {
    try {
      final fresh = await get<T>(path, query: query);

      if (fresh is Object) writeCached(path, fresh, query: query);

      return fresh;
    } on ApiException catch (e) {
      if (e.status != 0) rethrow;

      final copy = await readCached(path, query: query);

      if (copy is T) return copy;

      rethrow;
    }
  }

  Future<Object?> readCached(String path, {Map<String, dynamic>? query}) =>
      ResponseCache.read(ResponseCache.keyFor(_session.domain, path, query));

  void writeCached(
    String path,
    Object value, {
    Map<String, dynamic>? query,
  }) => ResponseCache.write(
    ResponseCache.keyFor(_session.domain, path, query),
    value,
  );

  /// [cached] as a single answer: the network's when it comes, the copy on
  /// disk when it does not. Throws like a plain GET when there is neither.
  ///
  /// For a paged screen, whose loader wants a Future rather than a stream and
  /// still has to paint in a stockroom with one bar of signal.
  Future<T> cachedOnce<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) =>
      cached<T>(path, query: query, headers: headers).last;

  Future<T> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) =>
      _send<T>(() => dio.post(
            path,
            data: body,
            queryParameters: query,
            options: Options(headers: headers),
          ));

  /// A POST that is worth nothing late: past [timeout] it is cancelled, not
  /// just forgotten, so the next one never runs beside it.
  Future<T> postWithin<T>(
    Duration timeout,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) async {
    final cancel = CancelToken();
    final timer = Timer(timeout, cancel.cancel);

    try {
      return await _send<T>(
        () => dio.post(
          path,
          data: body,
          queryParameters: query,
          cancelToken: cancel,
        ),
      );
    } finally {
      timer.cancel();
    }
  }

  Future<T> put<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) =>
      _send<T>(() => dio.put(
            path,
            data: body,
            queryParameters: query,
            options: Options(headers: headers),
          ));

  /// A write that survives having no signal.
  ///
  /// Sends it; if the network is simply not there, parks it in
  /// [OfflineQueue] under [label] and throws [WriteQueued] so the screen can
  /// say "saved, it will go out" instead of "failed". Anything the server
  /// actually answered — a 403, a 404, a 409 — is a real error and is thrown
  /// as one, because retrying it later will not help.
  ///
  /// Only for writes that are safe to send twice. See the note on
  /// [OfflineQueue].
  Future<void> queuedWrite(
    String method,
    String path, {
    required String label,
    Object? body,
    Map<String, dynamic>? query,
  }) async {
    // An older write to the same place is still waiting. Sent now, this one
    // would be overwritten when that one finally goes out.
    if (!await drain(path)) {
      await park(method, path, label: label, body: body, query: query);

      throw WriteQueued();
    }

    try {
      await _send<void>(
        () => dio.request(
          path,
          data: body,
          queryParameters: query,
          options: Options(method: method),
        ),
      );
    } on ApiException catch (e) {
      // Status 0 is this client's own "the request never reached anyone".
      if (e.status != 0) rethrow;

      await park(method, path, label: label, body: body, query: query);

      throw WriteQueued();
    }
  }

  /// Sends the parked writes if any is for a path starting with [prefix].
  /// False when some of them still have no signal to go out on.
  Future<bool> drain(String prefix) async {
    bool waiting() =>
        OfflineQueue.pending.value.any((w) => w.path.startsWith(prefix));

    if (waiting()) await OfflineQueue.flush(replay);

    return !waiting();
  }

  Future<void> park(
    String method,
    String path, {
    required String label,
    Object? body,
    Map<String, dynamic>? query,
  }) => OfflineQueue.add(
    PendingWrite(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      label: label,
      method: method,
      path: path,
      domain: _session.domain ?? '',
      body: body,
      query: query,
    ),
  );

  /// Sends one write back out of the queue, with the store header it was
  /// written for rather than the one currently on screen.
  Future<void> replay(PendingWrite write) async {
    try {
      await _send<void>(
        () => dio.request(
          write.path,
          data: write.body,
          queryParameters: write.query,
          options: Options(
            method: write.method,
            headers: {
              if (write.domain.isNotEmpty) 'X-Client-Domain': write.domain,
            },
          ),
        ),
      );
    } on ApiException catch (e) {
      // Still nothing out there: leave it queued. Anything else is the
      // server's final answer, and repeating it tomorrow will not change it.
      if (e.status == 0) rethrow;

      throw PendingWriteRejected(e.message, errorCode: e.errorCode);
    }
  }

  Future<T> delete<T>(String path, {Map<String, dynamic>? query}) =>
      _send<T>(() => dio.delete(path, queryParameters: query));

  Future<T> _send<T>(Future<Response<dynamic>> Function() run) async {
    final Response<dynamic> res;

    try {
      res = await run();
    } on DioException catch (e) {
      if (kDebugMode) debugPrint('[authdbg] dio ${e.type} ${e.requestOptions.method} ${e.requestOptions.path}: ${e.message} ${e.error}');
      throw ApiException(0, e.message ?? 'Network error');
    }

    final status = res.statusCode ?? 0;

    if (status < 200 || status >= 300) {
      final seconds = int.tryParse(res.headers.value('retry-after') ?? '');

      throw _toException(
        status,
        res.data,
        seconds == null ? null : Duration(seconds: seconds),
      );
    }

    // Endpoints that answer 204 / empty body are typed as void by the caller.
    if (res.data == null) return null as T;

    return res.data as T;
  }

  ApiException _toException(int status, dynamic data, Duration? retryAfter) {
    if (data is Map) {
      return ApiException(
        status,
        (data['message'] ?? data['error'] ?? 'Request failed ($status)').toString(),
        errorCode: (data['errorCode'] ?? data['code'] ?? data['error'])?.toString(),
        details: data['details'],
        next: data['next']?.toString(),
        retryAfter: retryAfter,
      );
    }

    final text = data?.toString();

    return ApiException(
      status,
      text == null || text.isEmpty ? 'Request failed ($status)' : text,
      retryAfter: retryAfter,
    );
  }
}

final apiProvider = Provider<KomeroApi>((ref) {
  return KomeroApi(ref.watch(sessionProvider.notifier));
});
