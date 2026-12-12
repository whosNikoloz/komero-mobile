import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'models/inventory.dart';
import 'models/order.dart';

export '../l10n/app_localizations.dart';

extension L10nX on BuildContext {
  /// `context.l.signIn` — shorter than L.of(context) at every call site.
  L get l => L.of(this);

  /// The active language tag, for intl's number and date formatters.
  String get localeTag => Localizations.localeOf(this).toLanguageTag();
}

/// Enum labels live here so no screen has to switch over them twice.
extension OrderLabels on L {
  String orderStatusLabel(OrderStatus status) => switch (status) {
        OrderStatus.pending => statusPending,
        OrderStatus.paid => statusPaid,
        OrderStatus.processing => statusProcessing,
        OrderStatus.shipped => statusShipped,
        OrderStatus.delivered => statusDelivered,
        OrderStatus.cancelled => statusCancelled,
        OrderStatus.refunded => statusRefunded,
      };

  String orderChannelLabel(OrderChannel channel) => switch (channel) {
        OrderChannel.webShop => channelWebShop,
        OrderChannel.b2b => channelB2B,
        OrderChannel.pos => channelPos,
      };
}

extension InventoryLabels on L {
  /// Why a stock number changed, in the operator's language.
  String movementReasonLabel(StockMovementReason reason) => switch (reason) {
        StockMovementReason.webReserve => reasonWebReserve,
        StockMovementReason.webRelease => reasonWebRelease,
        StockMovementReason.webSale => reasonWebSale,
        StockMovementReason.posSale => reasonPosSale,
        StockMovementReason.returned => reasonReturn,
        StockMovementReason.reversal => reasonReversal,
        StockMovementReason.adminSet => reasonAdminSet,
        StockMovementReason.adminAdjust => reasonAdminAdjust,
        StockMovementReason.importExcel => reasonImportExcel,
        StockMovementReason.importShopify => reasonImportShopify,
        StockMovementReason.transferOut => reasonTransferOut,
        StockMovementReason.transferIn => reasonTransferIn,
        StockMovementReason.finaSync => reasonFinaSync,
        StockMovementReason.reconciliation => reasonReconciliation,
        StockMovementReason.bundle => reasonBundle,
        StockMovementReason.count => reasonCount,
        StockMovementReason.openingBalance => reasonOpeningBalance,
        StockMovementReason.b2bReserve => reasonB2bReserve,
        StockMovementReason.b2bRelease => reasonB2bRelease,
        StockMovementReason.b2bSale => reasonB2bSale,
        StockMovementReason.other => reasonOther,
      };

  String locationKindLabel(StockLocationKind kind) => switch (kind) {
        StockLocationKind.warehouse => warehouse,
        StockLocationKind.store => store,
      };
}
