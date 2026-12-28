import 'package:flutter/widgets.dart';

import '../../core/net/api_client.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/sheet.dart';

/// The product a scan was refused for with [code], when the server offers to
/// add it. Null for every other refusal, which is shown as an error.
UnlistedProduct? unlistedProduct(ApiException e, String code) {
  final details = e.details;

  if (e.errorCode != code || details is! Map || details['product'] is! Map) {
    return null;
  }

  return UnlistedProduct.fromJson(
    (details['product'] as Map).cast<String, dynamic>(),
  );
}

/// Asks before a product joins a list it is not in. Closing the sheet is a no.
Future<bool> askToAdd(
  BuildContext context,
  UnlistedProduct product, {
  required String question,
  required String confirmLabel,
}) => confirmSheet(
  context,
  title: product.label,
  message: [
    if (product.details.isNotEmpty) product.details,
    context.l.stockHere(product.quantity),
    '',
    question,
  ].join('\n'),
  confirmLabel: confirmLabel,
);
