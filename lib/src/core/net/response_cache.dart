import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

/// Last-known-good copy of a GET response, on disk.
///
/// A cold start used to mean an empty screen with a spinner on it until the
/// network answered — twice over on the dashboard, which cannot draw anything
/// before `User/me` says what the operator may see. With this, a screen that
/// has been opened before paints its previous contents immediately and swaps
/// them for the fresh ones when they land, so a request's latency costs
/// freshness instead of the whole screen.
///
/// Raw JSON, not models: nothing needs a `toJson`, so caching another endpoint
/// is one line in its repository.
///
/// Files rather than SharedPreferences: prefs are read into memory whole at
/// launch, so parking a catalog page in there would slow down the very start
/// it is meant to speed up.
class ResponseCache {
  static const _dirName = 'komero_response_cache';

  /// A payload past this is not worth the disk — a 50-product page with full
  /// descriptions is well under it, and anything bigger is a list nobody
  /// scrolls to the end of anyway.
  static const _maxBytes = 512 * 1024;

  /// In front of the disk, so flipping back to a tab does not even wait on a
  /// file read.
  /// The last [_maxHot] used, oldest first.
  static final _hot = <String, Object>{};
  static const _maxHot = 80;

  static void _keep(String key, Object value) {
    _hot
      ..remove(key)
      ..[key] = value;

    if (_hot.length > _maxHot) _hot.remove(_hot.keys.first);
  }

  static Future<Directory>? _dir;

  static Future<Directory> _directory() => _dir ??= Future(() async {
    final base = await getApplicationSupportDirectory();

    final dir = await Directory(
      '${base.path}/$_dirName',
    ).create(recursive: true);

    unawaited(prune(dir));

    return dir;
  });

  /// Every search and filter leaves a file. Those nobody opened for two weeks,
  /// and the oldest past [keep], go; once per launch is plenty.
  static Future<void> prune(Directory dir, {int keep = 300}) async {
    try {
      final files = [
        await for (final file in dir.list())
          if (file is File) (file, (await file.stat()).modified),
      ]..sort((a, b) => b.$2.compareTo(a.$2));
      final old = DateTime.now().subtract(const Duration(days: 14));

      for (final (i, (file, modified)) in files.indexed) {
        if (i >= keep || modified.isBefore(old)) await file.delete();
      }
    } catch (_) {
      // Signed out meanwhile, or a file held open: the next launch does it.
    }
  }

  /// Keyed by store as well as by request: the same operator token reaches
  /// every store they run, so one store's products must never answer for
  /// another's.
  static String keyFor(
    String? domain,
    String path,
    Map<String, dynamic>? query,
  ) {
    final q = query == null || query.isEmpty
        ? ''
        : (query.entries.map((e) => '${e.key}=${e.value}').toList()..sort())
              .join('&');

    return '${domain ?? '-'}|$path|$q';
  }

  static Future<Object?> read(String key) async {
    final hot = _hot[key];

    if (hot != null) {
      _keep(key, hot);

      return hot;
    }

    try {
      final file = File('${(await _directory()).path}/${_fileName(key)}');

      if (!file.existsSync()) return null;

      final value = jsonDecode(await file.readAsString()) as Object;

      _keep(key, value);

      return value;
    } catch (_) {
      // A cache that cannot be read is a cache miss, never an error.
      return null;
    }
  }

  /// Fire and forget — the caller already has the fresh value on screen.
  static Future<void> write(String key, Object value) async {
    _keep(key, value);

    try {
      // Not on the UI thread: this runs just as the rows are being drawn.
      final body = await Isolate.run(() => jsonEncode(value));

      if (body.length > _maxBytes) return;

      await File(
        '${(await _directory()).path}/${_fileName(key)}',
      ).writeAsString(body, flush: false);
    } catch (_) {
      // Out of disk, or a payload with something unencodable in it.
    }
  }

  /// Sign-out: orders, customers and takings must not outlive the session on
  /// a device that may be handed to someone else.
  static Future<void> clear() async {
    _hot.clear();

    try {
      final dir = await _directory();

      if (dir.existsSync()) await dir.delete(recursive: true);

      _dir = null;
    } catch (_) {
      // Nothing to clear, or a file held open; the next write recreates it.
    }
  }

  /// Readable enough to debug, with the key's hash appended so two requests
  /// that sanitise to the same name cannot answer for each other.
  static String _fileName(String key) {
    final safe = key.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

    return '${safe.length > 100 ? safe.substring(0, 100) : safe}'
        '.${key.hashCode.toUnsigned(32)}.json';
  }
}
