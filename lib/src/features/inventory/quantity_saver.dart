import 'dart:async';

import '../../core/net/api_client.dart';

/// Saves typed quantities shortly after the last keystroke, one request at a
/// time and in order. A quantity stays in [waiting] until the server has it (or
/// the offline queue does), so a failed save is kept and sent again by the next
/// [flush].
class QuantitySaver {
  QuantitySaver(
    this._send, {
    required this.onChanged,
    this.delay = const Duration(milliseconds: 500),
  });

  final Future<void> Function(Map<String, int?> lines) _send;
  final void Function() onChanged;
  final Duration delay;

  /// What the endpoint takes in one save.
  static const maxLines = 500;

  final _waiting = <String, int?>{};
  Timer? _timer;
  Future<bool>? _running;

  /// Why the last save failed; null when it did not.
  ApiException? error;

  bool get isEmpty => _waiting.isEmpty;
  bool isWaiting(String productId) => _waiting.containsKey(productId);

  void set(String productId, int? quantity) {
    _waiting[productId] = quantity;
    _timer?.cancel();
    _timer = Timer(delay, flush);
    onChanged();
  }

  /// Forgets a quantity that was replaced by one that must not be saved.
  void drop(String productId) {
    _waiting.remove(productId);
    onChanged();
  }

  /// Forgets everything: the step it was typed for is over.
  void clear() {
    _timer?.cancel();
    _waiting.clear();
    error = null;
  }

  /// Sends everything typed so far; false when something could not be saved.
  Future<bool> flush() {
    _timer?.cancel();

    return _running ??= _run().whenComplete(() => _running = null);
  }

  Future<bool> _run() async {
    while (_waiting.isNotEmpty) {
      final batch = Map.fromEntries(_waiting.entries.take(maxLines));

      try {
        await _send(batch);
      } on WriteQueued {
        // Parked: the offline queue owns it now.
      } on ApiException catch (e) {
        error = e;
        onChanged();

        return false;
      }

      // What was typed while the save was on its way goes out next.
      _waiting.removeWhere(
        (id, quantity) => batch.containsKey(id) && batch[id] == quantity,
      );
      error = null;
      onChanged();
    }

    return true;
  }
}
