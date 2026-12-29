import '../../../models/recognition.dart';

enum ScanState { checking, found, probably, choose, unknown }

/// "One product" mode: turns answers for single pictures into something calm enough to show.
class SteadyOne {
  final _named = <String?>[]; // the last 3 pictures
  final _lists = <List<Candidate>>[]; // the last 4 pictures

  void reset() {
    _named.clear();
    _lists.clear();
  }

  (ScanState, List<Candidate>) add(RecognizedItem item) {
    // One picture can be a fluke: a product is named only when two of the last three agree on it.
    final named = item.status == 'match'
        ? item.candidates.first.productId
        : null;
    _push(_named, named, 3);
    _push(_lists, item.candidates, 4);
    if (named != null && _named.where((id) => id == named).length >= 2) {
      return (ScanState.found, [item.candidates.first]);
    }

    // Guesses jump about while the product moves into place, so the list is judged over the last four pictures.
    final seen = <String, int>{},
        sum = <String, double>{},
        latest = <String, Candidate>{};
    for (final c in _lists.expand((l) => l)) {
      seen[c.productId] = (seen[c.productId] ?? 0) + 1;
      sum[c.productId] = (sum[c.productId] ?? 0) + c.score;
      latest[c.productId] = c;
    }
    final ranked = latest.keys.toList()
      ..sort((a, b) => sum[b]!.compareTo(sum[a]!));
    final steady = [
      for (final id in ranked)
        if (seen[id]! >= _lists.length - 1 ||
            (id == ranked.first && sum[id]! / _lists.length > 0.3))
          latest[id]!,
    ];

    if (item.status == 'unknown' && steady.isEmpty) {
      return (ScanState.unknown, const []);
    }
    if (item.status == 'match' || _lists.length < 3 || steady.isEmpty) {
      return (ScanState.checking, const []);
    }
    return (steady.length == 1 ? ScanState.probably : ScanState.choose, steady);
  }

  static void _push<T>(List<T> list, T value, int most) {
    list.add(value);
    if (list.length > most) list.removeAt(0);
  }
}

/// "Several products" mode: an item is shown only when the previous picture had it in about the same place.
class SteadySeveral {
  List<RecognizedItem> _before = const [];

  void reset() => _before = const [];

  /// The items to draw. `sure` is false for "maybe this one": draw those with a question mark.
  List<({RecognizedItem item, bool sure})> add(List<RecognizedItem> items) {
    // Nothing to draw without a place and a name.
    final now = [
      for (final i in items)
        if (i.box?.length == 4 && i.candidates.isNotEmpty) i,
    ];
    final shown = <({RecognizedItem item, bool sure})>[];
    for (final item in now) {
      final same = _before.where(
        (b) =>
            b.candidates.first.productId == item.candidates.first.productId &&
            _overlap(b.box!, item.box!) > 0.25,
      );
      if (same.isEmpty) continue;
      shown.add((
        item: item,
        sure: item.status == 'match' && same.any((b) => b.status == 'match'),
      ));
    }
    _before = now;
    return shown;
  }

  static double _overlap(List<double> a, List<double> b) {
    double shared(int from, int to) {
      final d =
          (a[to] < b[to] ? a[to] : b[to]) -
          (a[from] > b[from] ? a[from] : b[from]);
      return d > 0 ? d : 0;
    }

    double area(List<double> x) => (x[2] - x[0]) * (x[3] - x[1]);
    final both = shared(0, 2) * shared(1, 3);
    return both / (area(a) + area(b) - both);
  }
}
