import 'package:flutter/foundation.dart';

import '../../../core/net/api_client.dart';
import '../../../models/recognition.dart';
import 'recognition_steadier.dart';

/// Sends camera pictures one at a time and reports what they show.
///
/// Never two requests at once, never two within half a second, and nothing
/// after [stop]: an answer to a picture from before it is dropped.
class RecognitionLoop {
  RecognitionLoop({
    required this.send,
    required this.onOne,
    required this.onSeveral,
    required this.onProblem,
    required this.onTired,
    this.live = false,
    this.now = DateTime.now,
  });

  static const gap = Duration(milliseconds: 500);
  static const patience = Duration(seconds: 30);

  final Future<List<RecognizedItem>> Function(
    Uint8List jpeg, {
    required bool several,
  })
  send;
  final void Function(ScanState state, List<Candidate> list) onOne;
  final void Function(List<({RecognizedItem item, bool sure})> items) onSeveral;
  final void Function(ApiException problem) onProblem;

  /// [patience] went by without a product being opened.
  final VoidCallback onTired;
  final DateTime Function() now;

  /// Keeps looking after a product is named, for the next one.
  final bool live;

  final _one = SteadyOne();
  final _several = SteadySeveral();
  bool _running = false;
  bool _wide = false;
  bool _busy = false;

  /// Changes with every start and stop, so late answers are ignored.
  int _round = 0;
  DateTime _notBefore = DateTime(0);
  DateTime _tiredAt = DateTime(0);

  /// The last "one product" picture that got an answer, for "Save this view".
  Uint8List? lastPicture;

  /// The product that was just opened. Still in view when its sheet closes, it
  /// would open again at once; it is offered as a card instead, until
  /// something else is in the square.
  String? opened;

  void start({required bool several}) {
    _round++;
    _wide = several;
    _one.reset();
    _several.reset();
    lastPicture = null;
    _tiredAt = now().add(patience);
    _running = true;
  }

  void stop() {
    _running = false;
    _round++;
  }

  /// Call this for every frame. [picture] runs only for a frame that is used,
  /// and is handed whether the whole frame is wanted.
  Future<void> onFrame(Future<Uint8List> Function(bool several) picture) async {
    final at = now();

    if (!_running || _busy) return;

    if (!at.isBefore(_tiredAt)) {
      stop();
      onTired();

      return;
    }

    if (at.isBefore(_notBefore)) return;

    _busy = true;
    _notBefore = at.add(gap);

    final round = _round;
    final wide = _wide;

    try {
      final jpeg = await picture(wide);

      if (round != _round) return;

      final items = await send(jpeg, several: wide);

      if (round != _round) return;

      if (wide) {
        onSeveral(_several.add(items));

        return;
      }

      lastPicture = jpeg;
      _report(_one.add(items.single));
    } on ApiException catch (e) {
      _wait(e);

      if (round == _round) _fail(e);
    } catch (e, stack) {
      // An answer or a frame this build cannot read.
      debugPrint('camera search: $e\n$stack');

      final problem = ApiException(-1, '');

      _wait(problem);

      if (round == _round) _fail(problem);
    } finally {
      _busy = false;
    }
  }

  void _report((ScanState, List<Candidate>) answer) {
    var (state, list) = answer;

    if (state == ScanState.found && live) {
      final id = list.first.productId;

      // Someone working through a shelf is not idle.
      if (id != opened) _tiredAt = now().add(patience);

      opened = id;
    } else if (state == ScanState.found) {
      if (list.first.productId == opened) {
        state = ScanState.probably;
      } else {
        opened = list.first.productId;
        stop();
      }
    } else if (state == ScanState.unknown) {
      opened = null;
    }

    onOne(state, list);
  }

  void _wait(ApiException e) {
    const down = Duration(seconds: 30);
    final asked = e.retryAfter;
    final wait = switch (e) {
      ApiException(errorCode: 'recognition_busy') =>
        asked ?? const Duration(seconds: 2),
      // The service is down: never sooner than this, whatever was asked.
      ApiException(status: 503) => asked != null && asked > down ? asked : down,
      ApiException(status: 429) => asked ?? const Duration(seconds: 10),
      // A broken picture: the next one can go straight away.
      ApiException(status: 400) => asked ?? Duration.zero,
      _ => asked ?? const Duration(seconds: 3),
    };
    final until = now().add(wait);

    if (until.isAfter(_notBefore)) _notBefore = until;
  }

  void _fail(ApiException e) {
    // Signed out, not allowed, or the store does not use it: asking again
    // will not change the answer.
    if (e.status == 401 || e.status == 403) stop();

    onProblem(e);
  }
}
