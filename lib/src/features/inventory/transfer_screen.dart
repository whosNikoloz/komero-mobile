import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../models/inventory.dart';
import '../../widgets/common.dart';
import '../../widgets/select.dart';
import '../../widgets/skeleton.dart';
import 'inventory_screen.dart'
    show
        locationsProvider,
        selectedLocationProvider,
        transferDestinationsProvider;

/// The start of a transfer: from where, to where, and a note. Pops with the new
/// [TransferOrder], whose products are chosen on its own screen.
class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  static List<SelectOption<String>> _options(List<StockLocation> locations) => [
    for (final loc in locations)
      SelectOption(
        value: loc.id,
        label: loc.name,
        icon: loc.kind == StockLocationKind.store
            ? LucideIcons.store
            : LucideIcons.warehouse,
      ),
  ];

  final _note = TextEditingController();

  String? _from;
  String? _to;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // The branch the rest of inventory is looking at is the one that orders.
    _to = ref.read(selectedLocationProvider);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _create(String from, String to) async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (from == to) {
      messenger.showSnackBar(SnackBar(content: Text(l.sameLocationError)));

      return;
    }

    setState(() => _busy = true);

    try {
      final created = await ref
          .read(inventoryRepositoryProvider)
          .createTransfer(
            fromLocationId: from,
            toLocationId: to,
            note: _note.text,
          );

      if (mounted) navigator.pop(created);
    } on ApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.status == 0
                ? l.noConnection
                : l.transferError(e.errorCode) ?? e.message,
          ),
        ),
      );

      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final everywhere = ref.watch(transferDestinationsProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text(l.newTransfer)),
      body: AsyncView(
        value: ref.watch(locationsProvider),
        loading: const SkeletonForm(hasMedia: false, fields: 3),
        onRetry: () => ref.invalidate(locationsProvider),
        data: (all) {
          // Ordered for one of the user's own branches, out of any.
          final own = all.where((e) => e.isActive && e.holdsStock).toList();
          final senders = everywhere ?? own;

          if (own.isEmpty || senders.length < 2) {
            return EmptyState(
              message: l.noResults,
              icon: LucideIcons.warehouse,
            );
          }

          final from = _from;
          final to = own.length == 1
              ? own.single.id
              : own.where((e) => e.id == _to).firstOrNull?.id;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              SelectField<String>(
                label: l.transferFrom,
                value: from,
                options: _options(senders),
                onChanged: (v) => setState(() => _from = v),
              ),
              const SizedBox(height: 12),
              SelectField<String>(
                label: l.transferTo,
                value: to,
                options: _options(own),
                onChanged: (v) => setState(() => _to = v),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _note,
                maxLength: 1000,
                maxLines: 2,
                decoration: InputDecoration(labelText: l.transferNote),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: from == null || to == null || _busy
                    ? null
                    : () => _create(from, to),
                child: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.primaryForeground,
                        ),
                      )
                    : Text(l.transferCreate),
              ),
            ],
          );
        },
      ),
    );
  }
}
