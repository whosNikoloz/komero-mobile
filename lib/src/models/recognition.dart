import 'inventory.dart';

/// One known product that may be the one in the picture. `product` is the same
/// JSON a barcode scan answers with.
class Candidate {
  Candidate(this.score, this.product);

  factory Candidate.fromJson(Map<String, dynamic> j) => Candidate(
    (j['score'] as num).toDouble(),
    BarcodeLookup.fromJson((j['product'] as Map).cast<String, dynamic>()),
  );

  final double score;
  final BarcodeLookup product;

  String get productId => product.productId;
}

class RecognizedItem {
  RecognizedItem(this.status, this.box, this.candidates);

  factory RecognizedItem.fromJson(Map<String, dynamic> j) => RecognizedItem(
    '${j['status']}',
    (j['box'] as List?)?.map((v) => (v as num).toDouble()).toList(),
    [
      for (final c in (j['candidates'] ?? const []) as List)
        Candidate.fromJson((c as Map).cast<String, dynamic>()),
    ],
  );

  /// `match`, `choose` or `unknown`.
  final String status;

  /// Left, top, right, bottom as fractions of the picture that was sent; null
  /// in "one product" mode.
  final List<double>? box;

  /// Best first.
  final List<Candidate> candidates;
}
