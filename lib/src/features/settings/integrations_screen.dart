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
import '../../widgets/select.dart';
import '../auth/access.dart';
import '../../models/perm.dart';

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
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(integrationsProvider);
          await ref.read(integrationsProvider.future);
        },
        child: AsyncView(
          value: integrations,
          loading: const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: SkeletonGroup(rows: 5),
          ),
          onRetry: () => ref.invalidate(integrationsProvider),
          data: (items) {
            if (items.isEmpty) {
              return EmptyState(
                message: l.noIntegrations,
                icon: Icons.extension_outlined,
              );
            }

            // Grouped by the backend's own category so payments do not read as
            // one list with a courier in the middle of it.
            final groups = <String, List<IntegrationStatus>>{};

            for (final i in items) {
              groups.putIfAbsent(i.category, () => []).add(i);
            }

            final categories = groups.keys.toList()..sort();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                for (final category in categories) ...[
                  SectionTitle(category.isEmpty ? l.integrations : category),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final (i, item) in groups[category]!.indexed)
                          _IntegrationTile(
                            integration: item,
                            isLast: i == groups[category]!.length - 1,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                Text(
                  l.integrationsWebNote,
                  style: TextStyle(
                    fontSize: 11.5,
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
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        border: widget.isLast
            ? null
            : Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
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
                          fontSize: 14,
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
              icon: Icons.more_vert,
              actions: [
                MenuAction(
                  label: l.testConnection,
                  icon: Icons.wifi_tethering_rounded,
                  onSelected: _test,
                ),
                if (item.isEnabled)
                  MenuAction(
                    label: l.disable,
                    icon: Icons.block_rounded,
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
