import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/admin_repositories.dart';
import '../../l10n_ext.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../../widgets/select.dart';
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';

final integrationsProvider = FutureProvider<List<IntegrationStatus>>(
  (ref) => ref.watch(integrationRepositoryProvider).statuses(),
);

/// The services the store is connected to — card gateways, couriers, the ERP —
/// grouped the way the backend categorises them.
///
/// The phone reports and switches these off, and asks the backend to call one
/// to check it still answers. Connecting a provider means pasting keys and
/// secrets, which stays on the web: a mistyped gateway key takes payments
/// down, and a phone keyboard is the worst place to type one.
class IntegrationsScreen extends ConsumerWidget {
  const IntegrationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final integrations = ref.watch(integrationsProvider);

    return AppScaffold(
      title: l.integrations,
      body: PullRefresh(
        onRefresh: () async {
          ref.invalidate(integrationsProvider);
          await ref.read(integrationsProvider.future);
        },
        child: AsyncView(
          value: integrations,
          loading: const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: SkeletonGroup(rows: 5),
          ),
          onRetry: () => ref.invalidate(integrationsProvider),
          data: (items) {
            if (items.isEmpty) {
              return EmptyState(
                message: l.noIntegrations,
                icon: LucideIcons.blocks,
              );
            }

            // Grouped by the backend's own category so payments do not read as
            // one list with a courier in the middle of it.
            final groups = <String, List<IntegrationStatus>>{};

            // By type number, which runs accounting, payments, delivery… and
            // keeps each category's providers in the web admin's order.
            final sorted = [...items]
              ..sort((a, b) => a.integrationType.compareTo(b.integrationType));

            for (final i in sorted) {
              groups.putIfAbsent(i.category, () => []).add(i);
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                for (final (n, category) in groups.keys.indexed) ...[
                  SectionTitle(
                    l.integrationCategory(category),
                    isFirst: n == 0,
                  ),
                  Column(
                    children: [
                      for (final (i, item) in groups[category]!.indexed)
                        _IntegrationTile(
                          integration: item,
                          isLast: i == groups[category]!.length - 1,
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                ],
                Text(
                  l.integrationsWebNote,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: c.textMuted,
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

class _IntegrationTile extends ConsumerStatefulWidget {
  const _IntegrationTile({required this.integration, required this.isLast});

  final IntegrationStatus integration;
  final bool isLast;

  @override
  ConsumerState<_IntegrationTile> createState() => _IntegrationTileState();
}

class _IntegrationTileState extends ConsumerState<_IntegrationTile> {
  bool _busy = false;

  Future<void> _test() async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l;

    setState(() => _busy = true);

    try {
      final res = await ref
          .read(integrationRepositoryProvider)
          .test(widget.integration.integrationType);

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            res.message.isEmpty
                ? (res.ok ? l.connectionOk : l.connectionFailed)
                : res.message,
          ),
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disable() async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);

    final ok = await confirmSheet(
      context,
      title: l.disableIntegration,
      message: l.disableIntegrationWarning(widget.integration.name),
      confirmLabel: l.disable,
      destructive: true,
    );

    if (!ok) return;

    setState(() => _busy = true);

    try {
      await ref
          .read(integrationRepositoryProvider)
          .disable(widget.integration.integrationType);
      ref.invalidate(integrationsProvider);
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
    final item = widget.integration;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: widget.isLast
            ? null
            : Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          _IntegrationLogo(integration: item),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.name.isEmpty
                            ? '#${item.integrationType}'
                            : item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: item.isEnabled ? c.text : c.textMuted,
                        ),
                      ),
                    ),
                    if (item.isPrimary) ...[
                      const SizedBox(width: 8),
                      StatusDot(label: l.primary, color: c.primary),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                StatusDot(
                  label: item.isEnabled ? l.enabled : l.disabled,
                  color: item.isEnabled ? c.success : c.textMuted,
                ),
              ],
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (ref.allowed(Perm.integrationsManage))
            MoreMenuButton(
              title: item.name.isEmpty ? null : item.name,
              icon: LucideIcons.ellipsis_vertical,
              actions: [
                MenuAction(
                  label: l.testConnection,
                  icon: LucideIcons.radio,
                  onSelected: _test,
                ),
                if (item.isEnabled)
                  MenuAction(
                    label: l.disable,
                    icon: LucideIcons.ban,
                    destructive: true,
                    onSelected: _disable,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The provider's own mark, from the same set the web admin shows; an icon of
/// what it does for the ones that have none (SFTP, basic sign-in).
class _IntegrationLogo extends StatelessWidget {
  const _IntegrationLogo({required this.integration});

  final IntegrationStatus integration;

  static const _size = 44.0;

  IconData get _icon => switch (integration.code) {
    'RequestProduct' => LucideIcons.clipboard_pen,
    'BasicAuth' => LucideIcons.key_round,
    'SMTP' => LucideIcons.mail,
    _ => switch (integration.category) {
      'Accounting' => LucideIcons.calculator,
      'Payment' => LucideIcons.credit_card,
      'Shipping' => LucideIcons.truck,
      'Marketing' => LucideIcons.megaphone,
      'Analytics' => LucideIcons.chart_no_axes_combined,
      'Storage' => LucideIcons.folder,
      'Authentication' => LucideIcons.log_in,
      'Messaging' => LucideIcons.message_circle,
      'Document' => LucideIcons.file_text,
      _ => LucideIcons.blocks,
    },
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // Same slug rule as the web admin's IntegrationLogo.
    final slug = integration.code.toLowerCase().replaceAll(
      RegExp('[^a-z0-9]'),
      '',
    );

    return Opacity(
      opacity: integration.isEnabled ? 1 : 0.5,
      child: Container(
        width: _size,
        height: _size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: c.surfaceHover,
          borderRadius: BorderRadius.circular(10),
        ),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Image.asset(
          'assets/integrations/$slug.png',
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) =>
              Icon(_icon, size: 22, color: c.textSecondary),
        ),
      ),
    );
  }
}
