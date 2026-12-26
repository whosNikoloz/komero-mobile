import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Writes that were made without a signal, kept until there is one.
///
/// Reading is cached ([ResponseCache]); writing was not, so a status change or
/// a stock correction made in a stockroom with one bar simply failed and the
/// operator's work was gone. These are the two things an operator does away
/// from the desk, which is the whole reason the app exists.
///
/// Only writes that are safe to repeat go in here — a status change and a
/// stock level are both "set this to that", so sending one twice lands in the
/// same place. Refunds, product creation and image uploads are never queued:
/// they move money or mint ids, and a silent replay of one is worse than an
/// error the operator can see.
class OfflineQueue {
  static const _fileName = 'komero_pending_writes.json';

  /// The UI watches this directly — a banner and a count, with no provider in
  /// between, because the queue is process-wide state that outlives any
  /// screen.
  static final pending = ValueNotifier<List<PendingWrite>>(const []);

  static Future<File>? _file;
  static Future<void>? _flushing;

  /// Writes the server refused when they were finally sent. They are dropped,
  /// so whoever listens has to tell the operator the work did not land.
  static final _dropped = StreamController<DroppedWrite>.broadcast(sync: true);
  static Stream<DroppedWrite> get dropped => _dropped.stream;

  static Future<File> _handle() => _file ??= Future(() async {
    final dir = await getApplicationSupportDirectory();

    return File('${dir.path}/$_fileName');
  });

  /// Called once at startup, so a write made yesterday is still there today.
  static Future<void> restore() async {
    try {
      final file = await _handle();

      if (!file.existsSync()) return;

      final raw = jsonDecode(await file.readAsString()) as List<dynamic>;

      pending.value = raw
          .map((e) => PendingWrite.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
    } catch (_) {
      // A queue we cannot read is an empty queue; never a crash on launch.
    }
  }

  static Future<void> add(PendingWrite write) async {
    pending.value = [...pending.value, write];

    await _save();
  }

  static Future<void> _remove(String id) async {
    pending.value = pending.value.where((w) => w.id != id).toList();

    await _save();
  }

  /// Drops everything. Sign-out only: the next operator must not inherit the
  /// last one's unsent work, and the token it would be sent with is gone.
  static Future<void> clear() async {
    pending.value = const [];

    await _save();
  }

  static Future<void> _save() async {
    try {
      await (await _handle()).writeAsString(
        jsonEncode([for (final w in pending.value) w.toJson()]),
        flush: true,
      );
    } catch (e) {
      debugPrint('[queue] could not persist: $e');
    }
  }

  /// Sends what is waiting, oldest first.
  ///
  /// Stops at the first network failure and keeps the rest: the order these
  /// were made in is the order they have to land in, and a half-applied queue
  /// is worse than a queue that waits. A write the server *rejects* (a 4xx —
  /// the order moved on, the product is gone) is dropped rather than retried
  /// forever; it is never going to succeed.
  ///
  /// A second caller joins the flush already running, so whoever awaits this
  /// knows the queue has been worked through.
  static Future<void> flush(Future<void> Function(PendingWrite write) send) {
    if (pending.value.isEmpty) return Future.value();

    return _flushing ??= _flush(send).whenComplete(() => _flushing = null);
  }

  static Future<void> _flush(
    Future<void> Function(PendingWrite write) send,
  ) async {
    while (pending.value.isNotEmpty) {
      final write = pending.value.first;

      try {
        await send(write);
        await _remove(write.id);
      } on PendingWriteRejected catch (e) {
        debugPrint('[queue] dropping ${write.label}: ${e.message}');
        await _remove(write.id);
        _dropped.add((write: write, reason: e));
      } catch (_) {
        // Still offline. Leave this one and everything behind it.
        return;
      }
    }
  }
}

typedef DroppedWrite = ({PendingWrite write, PendingWriteRejected reason});

/// One unsent write.
@immutable
class PendingWrite {
  const PendingWrite({
    required this.id,
    required this.label,
    required this.method,
    required this.path,
    required this.domain,
    this.body,
    this.query,
  });

  /// Unique per write, so a flush can remove exactly this one.
  final String id;

  /// What to call it in the banner: "Order #1042", "COURAGE T-SHIRT".
  final String label;

  /// `PUT` or `POST`.
  final String method;
  final String path;

  /// The store this was written for. Carried rather than taken from the
  /// session at send time: an operator who switches store before the signal
  /// comes back must not have yesterday's stock count applied to the new one.
  final String domain;

  final Object? body;
  final Map<String, dynamic>? query;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'method': method,
    'path': path,
    'domain': domain,
    'body': body,
    'query': query,
  };

  factory PendingWrite.fromJson(Map<String, dynamic> j) => PendingWrite(
    id: '${j['id']}',
    label: '${j['label'] ?? ''}',
    method: '${j['method'] ?? 'POST'}',
    path: '${j['path']}',
    domain: '${j['domain'] ?? ''}',
    body: j['body'],
    query: (j['query'] as Map?)?.cast<String, dynamic>(),
  );
}

/// The server answered, and said no. Thrown by the sender so [OfflineQueue]
/// knows to drop the write instead of keeping it forever.
class PendingWriteRejected implements Exception {
  const PendingWriteRejected(this.message, {this.errorCode});

  final String message;
  final String? errorCode;
}
