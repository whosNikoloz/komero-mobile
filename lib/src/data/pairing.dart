import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/net/api_client.dart';
import '../core/session.dart';

/// Signing in by scanning the QR the merchant's admin panel shows under
/// Settings → Komero app.
///
/// The QR carries no credential, only a store host and a one-use code. Since
/// the admin panel moved to an https link, it arrives in either of two shapes:
///
///  - `https://www.komero.ge/pair#h=<store host>&c=<code>`, what a phone's own
///    camera scans — the app claims that URL as a Universal Link / App Link, so
///    scanning it opens this app rather than a browser. The code sits in the
///    **fragment**, which no browser ever sends to a server;
///  - `komero://pair?h=<store host>&c=<code>`, the private scheme. Still
///    accepted: it is what the `/pair` web page falls back to, and what codes
///    minted by an older admin panel look like.
///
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

  /// Null for any other QR — a product barcode, a Wi-Fi code, an ordinary URL.
  static PairingCode? parse(String raw) {
    final uri = Uri.tryParse(raw.trim());

    if (uri == null) return null;

    final Map<String, String> params;

    if (uri.scheme == 'komero' && uri.host == 'pair') {
      params = uri.queryParameters;
    } else if (_isPairLink(uri)) {
      // The fragment is where the admin panel puts it, so that the code stays
      // out of web server logs and out of `Referer`. A link that ended up with
      // them in the query instead still works, rather than failing silently.
      params = uri.fragment.isNotEmpty
          ? Uri.splitQueryString(uri.fragment)
          : uri.queryParameters;
    } else {
      return null;
    }

    final host = (params['h'] ?? '').trim();
    final code = (params['c'] ?? '').trim();

    if (host.isEmpty || code.isEmpty) return null;
    // About to be put in a URL this app posts to and accepts a session from, so
    // it is checked rather than trusted: a hostname, with an optional port.
    if (!RegExp(r'^[A-Za-z0-9.-]+(:\d{1,5})?$').hasMatch(host)) return null;

    return PairingCode(host: host, code: code);
  }

  /// The hosts whose `/pair` link this app will act on.
  ///
  /// Narrow on purpose. The OS only ever delivers a verified `komero.ge` link,
  /// but [parse] is also fed whatever the camera scanner reads, and a QR that
  /// said `https://anywhere.example/pair#…` must not become a sign-in attempt
  /// — not because the code would work there, but because the link decides
  /// which host this app posts to and accepts a session from.
  static const _linkHosts = {'komero.ge', 'www.komero.ge'};

  /// `/pair`, and `/ka/pair` — the marketing site's locale middleware sends a
  /// browser from the first to the second, and a link shared from that address
  /// has to open the app too.
  static bool _isPairLink(Uri uri) {
    if (uri.scheme != 'https' && uri.scheme != 'http') return false;

    final host = uri.host.toLowerCase();
    // A debug build also answers for the site running on a developer's machine.
    final known =
        _linkHosts.contains(host) ||
        (kDebugMode && (host == 'localhost' || host == '127.0.0.1'));

    if (!known) return false;

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();

    return segments.isNotEmpty && segments.last == 'pair' && segments.length <= 2;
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
