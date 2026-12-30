import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/home_widgets.dart';
import '../../core/net/api_client.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/me.dart';
import '../../models/order.dart';
import '../../widgets/common.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/delivery_map.dart';
import '../../widgets/sheet.dart';
import 'orders_screen.dart' show ordersProvider;
import '../../widgets/select.dart';
import '../auth/access.dart';
import '../../widgets/product_thumb.dart';
import '../shell/app_route.dart';

final orderDetailProvider = FutureProvider.family<OrderDetail, String>(
  (ref, id) => ref.watch(orderRepositoryProvider).byId(id),
);

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final order = ref.watch(orderDetailProvider(orderId));
    final loaded = order.value;

    ref.listen(orderDetailProvider(orderId), (_, next) {
      final order = next.value;

      if (order != null) {
        syncFollowedOrder(
          order.id,
          order.status,
          label: l.orderStatusLabel(order.status),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(l.orderDetails),
        actions: [
          if (loaded != null && orderStep(loaded.status) != null)
            _FollowButton(order: loaded),
        ],
      ),
      body: AsyncView(
        value: order,
        onRetry: () => ref.invalidate(orderDetailProvider(orderId)),
        loading: const SkeletonForm(hasMedia: false, fields: 4),
        data: (order) => _OrderBody(order: order),
      ),
    );
  }
}

/// Keeps the order on the Lock Screen as a live activity. Not there at all on
/// a phone that has none.
class _FollowButton extends ConsumerStatefulWidget {
  const _FollowButton({required this.order});

  final OrderDetail order;

  @override
  ConsumerState<_FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<_FollowButton> {
  bool _supported = false;
  bool _following = false;

  String get _id => LiveActivity.orderId(widget.order.id);

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    if (!await LiveActivity.supported) return;

    final running = await LiveActivity.running();

    if (mounted) {
      setState(() {
        _supported = true;
        _following = running.contains(_id);
      });
    }
  }

  Future<void> _toggle() async {
    final l = context.l;
    final order = widget.order;

    if (_following) {
      await LiveActivity.end(_id);
      if (mounted) setState(() => _following = false);

      return;
    }

    final started = await LiveActivity.start(
      _id,
      kind: 'order',
      title: l.orderNumber(order.orderNumber ?? order.id.split('-').first),
      url: AppRoute(
        AppScreen.order,
        id: order.id,
        store: ref.read(sessionProvider).domain,
      ).url,
      state: LiveState(
        headline: l.orderStatusLabel(order.status),
        done: orderStep(order.status) ?? 0,
        total: kOrderSteps,
      ),
    );

    if (!mounted) return;

    if (started) {
      setState(() => _following = true);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.somethingWentWrong)));
    }
  }

  @override
  Widget build(BuildContext context) => !_supported
      ? const SizedBox.shrink()
      : IconButton(
          tooltip: _following ? context.l.unfollowOrder : context.l.followOrder,
          onPressed: _toggle,
          icon: Icon(
            _following ? LucideIcons.pin_off : LucideIcons.pin,
          ),
        );
}

const _pagePadding = EdgeInsets.fromLTRB(20, 20, 20, 32);

class _OrderBody extends ConsumerWidget {
  const _OrderBody({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;
    final canManage = [
      Perm.ordersStatus,
      Perm.ordersCancel,
      Perm.ordersRefund,
      Perm.ordersInvoice,
    ].any(ref.allowed);

    final content = <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.orderNumber(
                      order.orderNumber ?? order.id.split('-').first,
                    ),
                    style: TextStyle(
                      fontSize: 26,
                      letterSpacing: -0.6,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                ),
                StatusBadge(order.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              shortDate(order.date, locale: tag),
              style: TextStyle(fontSize: 14, color: c.textMuted),
            ),
            if (order.channel != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    order.channel == OrderChannel.pos
                        ? LucideIcons.store
                        : LucideIcons.globe,
                    size: 14,
                    color: c.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l.orderChannelLabel(order.channel!),
                    style: TextStyle(fontSize: 14, color: c.textSecondary),
                  ),
                ],
              ),
            ],
            if (order.trackingNumber != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    LucideIcons.truck,
                    size: 14,
                    color: c.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SelectableText(
                      order.trackingNumber!,
                      style: TextStyle(fontSize: 14, color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 26),
        if (order.customer != null) ...[
          SectionTitle(l.customer),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A company order is billed to the company, so the company is
              // the name on the card and the person is the contact under it.
              Text(
                order.isCompany && order.companyLabel.isNotEmpty
                    ? order.companyLabel
                    : order.customer!.fullName.isEmpty
                    ? l.guestOrder
                    : order.customer!.fullName,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                ),
              ),
              if (order.isCompany) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      LucideIcons.building,
                      size: 14,
                      color: c.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        (order.companyIdCode ?? '').isEmpty
                            ? l.legalEntity
                            : '${l.legalEntity} · ${l.companyIdCode}: '
                                  '${order.companyIdCode}',
                        style: TextStyle(
                          fontSize: 14,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (order.customer!.fullName.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    order.customer!.fullName,
                    style: TextStyle(fontSize: 15, color: c.textSecondary),
                  ),
                ],
              ],
              if (order.customer!.email.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  order.customer!.email,
                  style: TextStyle(fontSize: 15, color: c.textSecondary),
                ),
              ],
              if (order.customer!.phoneNumber.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  order.customer!.phoneNumber,
                  style: TextStyle(fontSize: 15, color: c.textSecondary),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  if (order.customer!.phoneNumber.isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _launch('tel:${order.customer!.phoneNumber}'),
                        icon: const Icon(LucideIcons.phone, size: 18),
                        label: Text(l.callCustomer),
                      ),
                    ),
                  if (order.customer!.phoneNumber.isNotEmpty &&
                      order.customer!.email.isNotEmpty)
                    const SizedBox(width: 10),
                  if (order.customer!.email.isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _launch(
                          'mailto:${order.customer!.email}'
                          '?subject=${Uri.encodeComponent(l.orderNumber(order.orderNumber ?? order.id))}',
                        ),
                        icon: const Icon(LucideIcons.mail, size: 18),
                        label: Text(l.emailCustomer),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 26),
        ],
        SectionTitle(l.items),
        Column(
          children: [
            for (var i = 0; i < order.orderItems.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: i == order.orderItems.length - 1
                      ? null
                      : Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    ProductThumb(
                      productId: order.orderItems[i].productId,
                      path: order.orderItems[i].image,
                      size: 56,
                      zoomable: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.orderItems[i].name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 15, color: c.text),
                          ),
                          // Bought below zero stock: this is the line the
                          // order is waiting on.
                          if (order.orderItems[i].isPreOrder) ...[
                            const SizedBox(height: 3),
                            StatusDot(label: l.preOrder, color: c.warning),
                          ],
                          if (order.orderItems[i].sku != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              order.orderItems[i].sku!,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${order.orderItems[i].quantity} × '
                      '${money(order.orderItems[i].price, currency: order.currency, locale: tag)}',
                      style: TextStyle(fontSize: 14, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 26),
        SectionTitle(l.payment),
        Column(
          children: [
            _MoneyRow(
              label: l.subtotal,
              value: money(
                order.subtotal,
                currency: order.currency,
                locale: tag,
              ),
            ),
            if (order.tax > 0)
              _MoneyRow(
                label: l.tax,
                value: money(
                  order.tax,
                  currency: order.currency,
                  locale: tag,
                ),
              ),
            if (order.shippingCost > 0)
              _MoneyRow(
                label: l.shipping,
                value: money(
                  order.shippingCost,
                  currency: order.currency,
                  locale: tag,
                ),
              ),
            if (order.discount > 0)
              _MoneyRow(
                label: l.discount,
                value:
                    '−${money(order.discount, currency: order.currency, locale: tag)}',
                valueColor: c.success,
              ),
            Divider(height: 20, color: c.border),
            _MoneyRow(
              label: l.total,
              value: money(
                order.total,
                currency: order.currency,
                locale: tag,
              ),
              bold: true,
            ),
            if (order.paymentMethod != null ||
                order.paymentStatus != null) ...[
              const SizedBox(height: 12),
              if (order.paymentMethod != null)
                _MoneyRow(
                  label: l.paymentMethod,
                  value: order.paymentMethod!,
                ),
              if (order.paymentStatus != null)
                _MoneyRow(
                  label: l.paymentStatus,
                  value: order.paymentStatus!,
                ),
            ],
          ],
        ),
        if (order.shippingAddress.isNotEmpty || order.hasPin) ...[
          const SizedBox(height: 26),
          SectionTitle(l.deliveryLocation),
          DeliveryMap(
            address: order.shippingAddress,
            latitude: order.shippingLatitude,
            longitude: order.shippingLongitude,
          ),
        ],
        if (order.trackingSteps.isNotEmpty) ...[
          const SizedBox(height: 26),
          SectionTitle(l.trackingHistory),
          _TrackingHistory(steps: order.trackingSteps),
        ],
        const SizedBox(height: 26),
        const PartBand(),
        const SizedBox(height: 20),
        if (!canManage)
          Text(
            l.permissionDenied,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: c.textMuted),
          ),
        if (canManage && order.isPos)
          // A till sale's status is owned by the till, not by this app.
          Row(
            children: [
              Icon(LucideIcons.info, size: 18, color: c.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.posOrderReadOnly,
                  style: TextStyle(fontSize: 14, color: c.textSecondary),
                ),
              ),
            ],
          )
    ];

    if (canManage && !order.isPos) {
      return _OrderActions(order: order, content: content);
    }

    return ListView(padding: _pagePadding, children: content);
  }

  static Future<void> _launch(String uri) async {
    final parsed = Uri.parse(uri);

    if (await canLaunchUrl(parsed)) await launchUrl(parsed);
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: bold ? 17 : 15,
                color: bold ? c.text : c.textSecondary,
                fontWeight: bold ? FontWeight.w600 : null,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 22 : 15,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: valueColor ?? c.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fulfilment, status changes, refunds and cancellation.
///
/// Note on refunds: a web order paid through United Payment, BOG or Flitt can
/// be refunded through the gateway (`api/admin/orders/{id}/refund`, see
/// `ORDER_REFUND_FRONTEND_GUIDE.md`) — that moves the money. Anything else
/// only has `Order/update-order-status` with `Refunded`, which records the
/// refund without moving money, and the copy says so.
class _OrderActions extends ConsumerStatefulWidget {
  const _OrderActions({required this.order, required this.content});

  final OrderDetail order;

  /// The order itself, above the actions and scrolling with them.
  final List<Widget> content;

  @override
  ConsumerState<_OrderActions> createState() => _OrderActionsState();
}

class _OrderActionsState extends ConsumerState<_OrderActions> {
  bool _busy = false;

  Future<void> _run(
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _busy = true);

    try {
      await action();

      ref.invalidate(orderDetailProvider(widget.order.id));
      ref.invalidate(ordersProvider);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } on WriteQueued {
      // Packed in a back room with no reception: the change is kept and will
      // go out by itself, which is a different thing from having failed.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l.savedOffline)));
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The full update form — status, tracking number, ETA and an internal note,
  /// the same four fields the web admin's "Quick Update" panel sends.
  Future<void> _edit({OrderStatus? preset, required String title}) async {
    final l = context.l;
    // One draft object owned by this call, shared by the sheet's body and its
    // pinned action, and disposed when the sheet closes.
    final draft = _StatusDraft(widget.order, preset);

    final result = await showKomeroSheet<_StatusUpdate>(
      context,
      onClosed: draft.dispose,
      title: title,
      subtitle: l.orderNumber(widget.order.orderNumber ?? widget.order.id),
      builder: (_) => _StatusFields(draft: draft),
      actions: [_StatusSubmit(draft: draft, label: title)],
    );

    if (result == null) return;

    final update = result;

    await _run(
      () => ref
          .read(orderRepositoryProvider)
          .updateStatus(
            orderId: widget.order.id,
            status: update.status,
            trackingNumber: update.tracking,
            estimatedDelivery: update.eta,
            description: update.note,
          ),
      l.statusUpdated,
    );
  }

  Future<void> _setStatus(OrderStatus status) async {
    final l = context.l;

    await _run(
      () => ref
          .read(orderRepositoryProvider)
          .updateStatus(orderId: widget.order.id, status: status),
      l.statusUpdated,
    );
  }

  /// The guarded gateway refund: a sheet that previews with `dryRun: true`,
  /// then executes with the token that preview returned.
  Future<void> _refundOnline() async {
    final refunded = await showKomeroSheet<bool>(
      context,
      title: context.l.refundPayment,
      subtitle: context.l.orderNumber(
        widget.order.orderNumber ?? widget.order.id.split('-').first,
      ),
      builder: (_) => _RefundSheet(order: widget.order),
    );

    if (refunded != true) return;

    ref.invalidate(orderDetailProvider(widget.order.id));
    ref.invalidate(ordersProvider);
  }

  /// The invoice PDF, handed to the OS share sheet: from there it prints,
  /// mails, or goes into whatever the shop uses. Downloading it to a folder
  /// the operator then has to find would be the long way round.
  Future<void> _invoice() async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _busy = true);

    try {
      final file = await ref
          .read(orderRepositoryProvider)
          .invoice(widget.order.id);

      final path = '${(await getTemporaryDirectory()).path}/${file.fileName}';

      await File(path).writeAsBytes(file.bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'application/pdf')],
          fileNameOverrides: [file.fileName],
          subject: l.orderNumber(
            widget.order.orderNumber ?? widget.order.id.split('-').first,
          ),
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final l = context.l;
    final reason = await promptSheet(
      context,
      title: l.cancelOrder,
      label: l.cancelReason,
      confirmLabel: l.cancelOrder,
      destructive: true,
    );

    if (reason == null || reason.isEmpty) return;

    // A status change, like the web admin: `cancel-order` is the shopper's own
    // endpoint and refuses anyone else.
    await _run(
      () => ref
          .read(orderRepositoryProvider)
          .updateStatus(
            orderId: widget.order.id,
            status: OrderStatus.cancelled,
            description: reason,
          ),
      l.orderCancelled,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final status = widget.order.status;

    final mayStatus = ref.allowed(Perm.ordersStatus);
    final mayRefund = ref.allowed(Perm.ordersRefund);

    final canFulfil =
        status == OrderStatus.paid || status == OrderStatus.processing;
    final canDeliver = status == OrderStatus.shipped;
    final canCancel =
        ref.allowed(Perm.ordersCancel) &&
        (status == OrderStatus.pending ||
            status == OrderStatus.paid ||
            status == OrderStatus.processing);
    // A manual "mark as refunded" is only offered when the payment cannot be
    // sent back through its gateway — two refund buttons would be a trap.
    final canRefundOnline = RefundResult.canRefund(
      provider: widget.order.paymentProvider,
      paymentStatus: widget.order.paymentStatus,
    );
    final canRefund =
        !canRefundOnline &&
        (status == OrderStatus.paid || status == OrderStatus.delivered);

    // Exactly one thing is the next step for an order in a given state, and it
    // is the only action that gets to be a button. Everything else an operator
    // might also want is in the card below it: five identical full-width
    // buttons made the page end in a ladder where the real decision was no
    // easier to find than printing an invoice.
    final (IconData, String, VoidCallback)? primary = switch (status) {
      _ when !mayStatus => null,
      OrderStatus.pending => (
        LucideIcons.package,
        l.statusProcessing,
        () => _setStatus(OrderStatus.processing),
      ),
      _ when canFulfil => (
        LucideIcons.truck,
        l.markAsFulfilled,
        () => _edit(preset: OrderStatus.shipped, title: l.markAsFulfilled),
      ),
      _ when canDeliver => (
        LucideIcons.circle_check,
        l.statusDelivered,
        () => _setStatus(OrderStatus.delivered),
      ),
      _ => null,
    };

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: _pagePadding,
            children: [
              ...widget.content,
              ActionGroup(
                busy: _busy,
                children: [
                  if (canRefundOnline && mayRefund)
                    ActionTile(
                      icon: LucideIcons.undo_2,
                      label: l.refundPayment,
                      onTap: _busy ? null : _refundOnline,
                    ),
                  if (canRefund && mayRefund)
                    ActionTile(
                      icon: LucideIcons.undo_2,
                      label: l.markRefunded,
                      // The one action here whose name does not say what it does:
                      // it records a refund, it does not send one.
                      note: l.refundWarning,
                      onTap: _busy
                          ? null
                          : () async {
                              final ok = await confirmSheet(
                                context,
                                title: l.markRefunded,
                                message: l.refundWarning,
                                confirmLabel: l.markRefunded,
                              );

                              if (ok) await _setStatus(OrderStatus.refunded);
                            },
                    ),
                  if (ref.allowed(Perm.ordersInvoice))
                    ActionTile(
                      icon: LucideIcons.receipt_text,
                      label: l.invoice,
                      onTap: _busy ? null : _invoice,
                    ),
                  if (mayStatus)
                    ActionTile(
                      icon: LucideIcons.pencil,
                      label: l.updateStatus,
                      onTap: _busy ? null : () => _edit(title: l.updateStatus),
                    ),
                  if (canCancel)
                    ActionTile(
                      icon: LucideIcons.x,
                      label: l.cancelOrder,
                      destructive: true,
                      onTap: _busy ? null : _cancel,
                    ),
                ],
              ),
            ],
          ),
        ),
        if (primary case (final icon, final label, final run))
          BottomAction(
            child: FilledButton.icon(
              onPressed: _busy ? null : run,
              icon: Icon(icon, size: 20),
              label: Text(label),
            ),
          ),
      ],
    );
  }
}

/// What the sheet hands back to `_edit()`.
typedef _StatusUpdate = ({
  OrderStatus status,
  String? tracking,
  DateTime? eta,
  String? note,
});

/// The in-progress update, owned by `_edit()` so the sheet's body and its
/// pinned action share one source of truth without module-level state.
class _StatusDraft extends ChangeNotifier {
  _StatusDraft(OrderDetail order, OrderStatus? preset)
    : tracking = TextEditingController(text: order.trackingNumber ?? ''),
      note = TextEditingController(),
      _status = preset ?? order.status,
      _eta = order.estimatedDelivery;

  final TextEditingController tracking;
  final TextEditingController note;
  OrderStatus _status;
  DateTime? _eta;

  OrderStatus get status => _status;

  set status(OrderStatus value) {
    _status = value;
    notifyListeners();
  }

  DateTime? get eta => _eta;

  set eta(DateTime? value) {
    _eta = value;
    notifyListeners();
  }

  static String? _trimmed(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  _StatusUpdate get value => (
    status: _status,
    tracking: _trimmed(tracking),
    eta: _eta,
    note: _trimmed(note),
  );

  @override
  void dispose() {
    tracking.dispose();
    note.dispose();
    super.dispose();
  }
}

/// Status, tracking number, ETA and internal note — what the update sends.
class _StatusFields extends ConsumerWidget {
  const _StatusFields({required this.draft});

  final _StatusDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;

    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectField<OrderStatus>(
            label: l.status,
            value: draft.status,
            options: [
              for (final s in OrderStatus.values)
                if (s == draft.status ||
                    ref.allowedNow(switch (s) {
                      OrderStatus.cancelled => Perm.ordersCancel,
                      OrderStatus.refunded => Perm.ordersRefund,
                      _ => Perm.ordersStatus,
                    }))
                SelectOption(value: s, label: l.orderStatusLabel(s)),
            ],
            onChanged: (v) => draft.status = v,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: draft.tracking,
            decoration: InputDecoration(
              labelText: l.trackingNumber,
              hintText: l.trackingNumberHint,
              prefixIcon: const Icon(LucideIcons.qr_code),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate:
                    draft.eta ?? DateTime.now().add(const Duration(days: 3)),
                firstDate: DateTime.now().subtract(const Duration(days: 1)),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );

              if (picked != null) draft.eta = picked;
            },
            icon: const Icon(LucideIcons.calendar, size: 18),
            label: Text(
              draft.eta == null
                  ? l.estimatedDelivery
                  : '${l.estimatedDelivery}: '
                        '${draft.eta!.day}.${draft.eta!.month}.${draft.eta!.year}',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: draft.note,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: l.internalNote,
              hintText: l.internalNoteHint,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusSubmit extends StatelessWidget {
  const _StatusSubmit({required this.draft, required this.label});

  final _StatusDraft draft;
  final String label;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: () => Navigator.pop(context, draft.value),
      icon: const Icon(LucideIcons.check, size: 18),
      label: Text(label),
    );
  }
}

/// The order's status history, oldest first — the web admin's "Tracking
/// History" list as a timeline.
class _TrackingHistory extends StatelessWidget {
  const _TrackingHistory({required this.steps});

  final List<TrackingStep> steps;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.only(top: 5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: steps[i].completed ? c.success : c.border,
                      ),
                    ),
                    if (i != steps.length - 1)
                      Expanded(child: Container(width: 1, color: c.border)),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i == steps.length - 1 ? 0 : 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.orderStatusLabel(steps[i].status),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                        if (steps[i].description != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              steps[i].description!,
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 2),
                        Text(
                          shortDate(steps[i].date, locale: tag),
                          style: TextStyle(fontSize: 11, color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The gateway refund, as the guarded two-step write the backend expects:
/// `dryRun: true` answers a merchant-facing summary and a confirm token, and
/// only a second call carrying that token moves money. Pops `true` once the
/// money has gone back, so the caller can refresh the order.
class _RefundSheet extends ConsumerStatefulWidget {
  const _RefundSheet({required this.order});

  final OrderDetail order;

  @override
  ConsumerState<_RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends ConsumerState<_RefundSheet> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();

  RefundResult? _preview;

  /// Set on `refund_unconfirmed`: the refund was sent and the gateway has not
  /// confirmed it. Neither a failure nor a success, so it stays on screen
  /// instead of going past as a snackbar.
  ApiException? _unconfirmed;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// Null means "refund everything that is left on the payment".
  num? get _parsedAmount {
    final text = _amount.text.trim();

    return text.isEmpty ? null : num.tryParse(text.replaceAll(',', '.'));
  }

  bool get _amountInvalid {
    final text = _amount.text.trim();

    if (text.isEmpty) return false;

    final value = _parsedAmount;

    return value == null || value <= 0;
  }

  Future<void> _run({required bool dryRun}) async {
    final l = context.l;

    setState(() {
      _busy = true;
      _unconfirmed = null;
    });

    try {
      final res = await ref
          .read(orderRepositoryProvider)
          .refund(
            orderId: widget.order.id,
            dryRun: dryRun,
            amount: _parsedAmount,
            reason: _reason.text.trim(),
            confirmToken: dryRun ? null : _preview?.confirmToken,
          );

      if (!mounted) return;

      if (dryRun) {
        setState(() => _preview = res);

        return;
      }

      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.summary.isEmpty ? l.refundSent : res.summary),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      if (e.errorCode == kRefundUnconfirmed) {
        setState(() {
          _unconfirmed = e;
          _preview = null;
        });

        return;
      }

      // Every other code already names its cause in `message`, with `next` as
      // the hint. A failed execute invalidates the token, so start over.
      setState(() {
        if (!dryRun) _preview = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text([e.message, if (e.next != null) e.next!].join('\n')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final tag = context.localeTag;
    final preview = _preview;
    final unconfirmed = _unconfirmed;
    final provider = (preview?.provider.isNotEmpty ?? false)
        ? preview!.provider
        : (widget.order.paymentProvider ?? '');
    final isBog = provider.toLowerCase() == 'bog';
    final currency = (preview?.currency.isNotEmpty ?? false)
        ? preview!.currency
        : widget.order.currency;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.refundThroughGateway(provider),
          style: TextStyle(fontSize: 13, height: 1.45, color: c.textSecondary),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _amount,
          enabled: !_busy,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '${l.refundAmount} ($currency)',
            hintText: widget.order.total.toStringAsFixed(2),
            helperText: _amountInvalid ? null : l.refundAmountHint,
            helperMaxLines: 2,
            errorText: _amountInvalid ? l.refundAmountInvalid : null,
          ),
          // Any edit invalidates the preview: a confirm token belongs to the
          // exact amount and reason its dry run was asked about.
          onChanged: (_) => setState(() => _preview = null),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          enabled: !_busy,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l.refundReason,
            hintText: l.refundReasonHint,
          ),
          onChanged: (_) => setState(() => _preview = null),
        ),
        const SizedBox(height: 16),
        if (unconfirmed != null)
          _RefundNotice(
            title: unconfirmed.message,
            body: unconfirmed.next ?? l.refundUnconfirmedHint,
          )
        else if (preview != null)
          _RefundNotice(
            title: preview.summary,
            body:
                '${l.refundAlreadyRefunded}: '
                '${money(preview.alreadyRefunded, currency: currency, locale: tag)}',
          )
        else
          Text(
            l.refundFullNotice,
            style: TextStyle(fontSize: 12, height: 1.4, color: c.textMuted),
          ),
        if (isBog) ...[
          const SizedBox(height: 10),
          Text(
            l.refundBogNotice,
            style: TextStyle(fontSize: 12, height: 1.4, color: c.textMuted),
          ),
        ],
        const SizedBox(height: 20),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
        FilledButton(
          // The execute call is what the double-press guard is for: a BOG
          // refund waits on the bank, so the button stays dead until it
          // answers.
          onPressed:
              _busy ||
                  _amountInvalid ||
                  (preview != null && preview.confirmToken == null)
              ? null
              : () => _run(dryRun: preview == null),
          style: preview == null
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: c.error,
                  foregroundColor: c.primaryForeground,
                ),
          child: Text(preview == null ? l.refundReview : l.refundNow),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }
}

/// The highlighted block the refund summary and the unconfirmed warning share.
class _RefundNotice extends StatelessWidget {
  const _RefundNotice({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.warning.withValues(alpha: 0.10),
        border: Border.all(color: c.warning.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: c.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(fontSize: 12, height: 1.4, color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}
