import 'package:dio/dio.dart';

import '../core/net/api_client.dart';
import '../core/session.dart';

/// Signing in by scanning the QR the merchant's admin panel shows under
/// Settings → Komero app.
///
/// The QR carries no credential, only `komero://pair?h=<store host>&c=<code>`.
/// The code is traded for the admin's session at the store's own
/// `/api/admin/mobile-pair/claim`, which spends it — it works once and for two
/// minutes. The session that comes back is still checked against `User/me`
/// before it is kept, exactly as a typed sign-in is.
class PairingCode {
  const PairingCode({required this.host, required this.code});

  /// The host to claim at, with its port when there is one. Not necessarily the
  /// tenant domain: in dev, and on a b2b host, they differ — which is why the
  /// claim answers with the domain rather than this being assumed to be it.
  final String host;
  final String code;

  /// Null for any other QR — a product barcode, a Wi-Fi code, a URL.
  static PairingCode? parse(String raw) {
    final uri = Uri.tryParse(raw.trim());

    if (uri == null || uri.scheme != 'komero' || uri.host != 'pair') return null;

    final host = (uri.queryParameters['h'] ?? '').trim();
    final code = (uri.queryParameters['c'] ?? '').trim();

    if (host.isEmpty || code.isEmpty) return null;

    return PairingCode(host: host, code: code);
  }

  /// Plain HTTP only for a store being run on a development machine — a public
  /// store is always HTTPS, and the code must never cross a network in clear.
  String get claimUrl {
    final name = host.split(':').first;
    final local =
        name == 'localhost' ||
        name == '127.0.0.1' ||
        name.startsWith('192.168.') ||
        name.startsWith('10.');

    return '${local ? 'http' : 'https'}://$host/api/admin/mobile-pair/claim';
  }
}

/// Trades a scanned code for the session behind it. Throws [ApiException] when
/// the code has been used, has expired, or the store cannot be reached.
Future<({String token, String domain})> claimPairing(
  PairingCode pairing, {
  Dio? client,
}) async {
  final dio =
      client ??
      Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          validateStatus: (_) => true,
          headers: {'Accept': 'application/json'},
        ),
      );

  final Response<dynamic> res;

  try {
    res = await dio.post<dynamic>(
      pairing.claimUrl,
      data: {'code': pairing.code},
      options: Options(contentType: Headers.jsonContentType),
    );
  } on DioException catch (e) {
    throw ApiException(0, e.message ?? 'Network error');
  }

  final status = res.statusCode ?? 0;
  final body = res.data is Map ? res.data as Map : const {};

  if (status < 200 || status >= 300) {
    throw ApiException(status, '${body['error'] ?? 'Request failed ($status)'}');
  }

  final token = '${body['token'] ?? ''}';
  final domain = SessionController.normalizeDomain('${body['domain'] ?? ''}');

  // A store that answers 200 with nothing usable is as unusable as one that
  // answers 404, and must not reach the session as a half-made login.
  if (token.isEmpty || domain.isEmpty) {
    throw ApiException(502, 'That code did not return a session');
  }

  return (token: token, domain: domain);
}
