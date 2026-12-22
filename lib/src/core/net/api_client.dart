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
  ApiException(this.status, this.message, {this.errorCode, this.details, this.next});

  final int status;
  final String message;
  final String? errorCode;
  final Object? details;

  /// The server's hint for what to do next; show it under [message].
  final String? next;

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
        onResponse: (response, handler) {
          // Operator JWTs have no refresh token — a 401 means re-login, so drop
          // the session here rather than letting every screen handle it.
          final code = response.statusCode ?? 0;
          if (code >= 400 && code != 401) {
            final body = '${response.data}';
            debugPrint('[authdbg] $code ${response.requestOptions.method} ${response.requestOptions.path} ${response.requestOptions.queryParameters} domain=${response.requestOptions.headers['X-Client-Domain']} body=${body.length > 300 ? body.substring(0, 300) : body}');
          }
          if (response.statusCode == 401) {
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

      await OfflineQueue.add(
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

      throw WriteQueued();
    }
  }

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

      throw PendingWriteRejected(e.message);
    }
  }

  Future<T> delete<T>(String path, {Map<String, dynamic>? query}) =>
      _send<T>(() => dio.delete(path, queryParameters: query));

  Future<T> _send<T>(Future<Response<dynamic>> Function() run) async {
    final Response<dynamic> res;

    try {
      res = await run();
    } on DioException catch (e) {
      debugPrint('[authdbg] dio ${e.type} ${e.requestOptions.method} ${e.requestOptions.path}: ${e.message} ${e.error}');
      throw ApiException(0, e.message ?? 'Network error');
    }

    final status = res.statusCode ?? 0;

    if (status < 200 || status >= 300) throw _toException(status, res.data);

    // Endpoints that answer 204 / empty body are typed as void by the caller.
    if (res.data == null) return null as T;

    return res.data as T;
  }

  ApiException _toException(int status, dynamic data) {
    if (data is Map) {
      return ApiException(
        status,
        (data['message'] ?? data['error'] ?? 'Request failed ($status)').toString(),
        errorCode: (data['errorCode'] ?? data['code'] ?? data['error'])?.toString(),
        details: data['details'],
        next: data['next']?.toString(),
      );
    }

    final text = data?.toString();

    return ApiException(
      status,
      text == null || text.isEmpty ? 'Request failed ($status)' : text,
    );
  }
}

final apiProvider = Provider<KomeroApi>((ref) {
  return KomeroApi(ref.watch(sessionProvider.notifier));
});
