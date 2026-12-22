import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/admin_repositories.dart';
import '../../l10n_ext.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../auth/access.dart';
import '../../models/perm.dart';

final shippingZonesProvider = FutureProvider<List<ShippingZone>>(
  (ref) => ref.watch(shippingRepositoryProvider).zones(),
);

/// Where the store delivers and what it charges. The phone changes the two
/// numbers a shop actually revises — the delivery price and the basket that
/// makes it free — and switches zones and rules on and off. Creating zones,
/// weight brackets and distance maths stays on the web, where the whole table
/// is visible at once.
class DeliveryScreen extends ConsumerWidget {
  const DeliveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final zones = ref.watch(shippingZonesProvider);

    return AppScaffold(
      title: l.deliveryZones,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(shippingZonesProvider);
          await ref.read(shippingZonesProvider.future);
        },
        child: AsyncView(
          value: zones,
          loading: const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: SkeletonGroup(rows: 3),
          ),
          onRetry: () => ref.invalidate(shippingZonesProvider),
          data: (items) {
            if (items.isEmpty) {
              return EmptyState(
                message: l.noDeliveryZones,
                icon: Icons.map_outlined,
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                for (final zone in items) ...[
                  _ZoneCard(zone: zone),
                  const SizedBox(height: 14),
                ],
                Text(
                  l.deliveryWebNote,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: context.c.textMuted,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ZoneCard extends ConsumerStatefulWidget {
  const _ZoneCard({required this.zone});

  final ShippingZone zone;

  @override
  ConsumerState<_ZoneCard> createState() => _ZoneCardState();
}

class _ZoneCardState extends ConsumerState<_ZoneCard> {
  bool _busy = false;

  Future<void> _run(
    Future<void> Function(ShippingRepository repo) action,
  ) async {
    setState(() => _busy = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      await action(ref.read(shippingRepositoryProvider));
      ref.invalidate(shippingZonesProvider);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;
    final zone = widget.zone;
    final mayManage = ref.allowed(Perm.shippingManage);

    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      zone.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: zone.isActive ? c.text : c.textMuted,
                      ),
                    ),
                    if (zone.cities.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        zone.cities,
                        maxLines: 2,
                        style: TextStyle(fontSize: 11.5, color: c.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Switch(
                  value: zone.isActive,
                  onChanged: !mayManage
                      ? null
                      : (on) => _run(
                          (repo) =>
                              repo.setZoneActive(zone: zone, isActive: on),
                        ),
                ),
            ],
          ),
          if (zone.fromRate case final rate?) ...[
            const SizedBox(height: 4),
            Text(
              l.deliveryFrom(money(rate, locale: tag)),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 6),
          if (zone.rules.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l.noDeliveryRules,
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
            )
          else
            for (final rule in zone.rules)
              _RuleRow(
                rule: rule,
                busy: _busy || !mayManage,
                onEdit: () => _editRule(rule),
                onToggle: (on) =>
                    _run((repo) => repo.saveRule(rule: rule, isActive: on)),
              ),
        ],
      ),
    );
  }

  Future<void> _editRule(ShippingRule rule) async {
    final result = await showKomeroSheet<({num base, num? free})>(
      context,
      title: rule.name.isEmpty ? context.l.deliveryRate : rule.name,
      subtitle: widget.zone.name,
      builder: (_) => _RuleForm(rule: rule),
    );

    if (result == null) return;

    await _run(
      (repo) => repo.saveRule(
        rule: rule,
        baseRate: result.base,
        freeShippingThreshold: result.free,
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.rule,
    required this.busy,
    required this.onEdit,
    required this.onToggle,
  });

  final ShippingRule rule;
  final bool busy;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final tag = context.localeTag;

    final method = switch (rule.method) {
      ShippingMethod.flat => l.methodFlat,
      ShippingMethod.weight => l.methodWeight,
      ShippingMethod.orderValue => l.methodOrderValue,
      ShippingMethod.distance => l.methodDistance,
    };

    final free = rule.freeShippingThreshold;

    return InkWell(
      onTap: busy ? null : onEdit,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rule.name.isEmpty ? method : rule.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: rule.isActive ? c.text : c.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      method,
                      if (free != null && free > 0)
                        l.freeOver(
                          money(free, currency: rule.currency, locale: tag),
                        ),
                      if (rule.estimatedDeliveryDays case final days?)
                        l.deliveryDays(days.toInt()),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              money(rule.baseRate, currency: rule.currency, locale: tag),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
            Switch(value: rule.isActive, onChanged: busy ? null : onToggle),
          ],
        ),
      ),
    );
  }
}

/// The delivery price and the basket that makes it free. Everything else on a
/// rule is left as the web set it — this sheet sends the rest back unchanged.
class _RuleForm extends StatefulWidget {
  const _RuleForm({required this.rule});

  final ShippingRule rule;

  @override
  State<_RuleForm> createState() => _RuleFormState();
}

class _RuleFormState extends State<_RuleForm> {
  late final _base = TextEditingController(
    text: widget.rule.baseRate.toString(),
  );
  late final _free = TextEditingController(
    text: widget.rule.freeShippingThreshold?.toString() ?? '',
  );

  @override
  void dispose() {
    _base.dispose();
    _free.dispose();
    super.dispose();
  }

  num? get _parsedBase => num.tryParse(_base.text.trim().replaceAll(',', '.'));

  num? get _parsedFree {
    final text = _free.text.trim();

    return text.isEmpty ? null : num.tryParse(text.replaceAll(',', '.'));
  }

  bool get _valid {
    final base = _parsedBase;

    if (base == null || base < 0) return false;

    final text = _free.text.trim();

    return text.isEmpty || (_parsedFree != null && _parsedFree! >= 0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _base,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '${l.deliveryRate} (${widget.rule.currency})',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _free,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l.freeDeliveryOver,
            helperText: l.freeDeliveryHint,
            helperMaxLines: 2,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(context, (
                  base: _parsedBase!,
                  free: _parsedFree,
                ))
              : null,
          child: Text(l.save),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }
}
