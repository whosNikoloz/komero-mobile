import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../data/admin_repositories.dart';
import '../../l10n_ext.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/sheet.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;
import '../../widgets/select.dart';

final operatorsProvider = FutureProvider<List<Operator>>(
  (ref) => ref.watch(operatorRepositoryProvider).list(),
);

/// The permission keys this backend knows about. Fetched once per visit: the
/// catalog is what the checkbox list is built from, so a hardcoded copy here
/// would quietly hide any permission added on the server.
final permissionCatalogProvider = FutureProvider<List<String>>(
  (ref) => ref.watch(operatorRepositoryProvider).permissionCatalog(),
);

/// Who else can sign in to this store, and what each of them may do. Owner-only
/// — the backend refuses it for a Member, and offering the screen to someone
/// who will be refused is worse than hiding it.
class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final me = ref.watch(meProvider).value;
    final canManage =
        me?.isPlatformAdmin == true || me?.tenant?.role == 'Owner';
    final operators = ref.watch(operatorsProvider);

    if (!canManage) {
      return AppScaffold(
        title: l.staff,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              l.ownerOnly,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.textMuted),
            ),
          ),
        ),
      );
    }

    return AppScaffold(
      title: l.staff,
      actions: [
        IconButton(
          tooltip: l.addNew,
          onPressed: () => _edit(context, ref, null),
          icon: const Icon(Icons.person_add_alt_1_outlined),
        ),
        const SizedBox(width: 4),
      ],
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(operatorsProvider);
          await ref.read(operatorsProvider.future);
        },
        child: AsyncView(
          value: operators,
          onRetry: () => ref.invalidate(operatorsProvider),
          data: (items) {
            if (items.isEmpty) {
              return EmptyState(
                message: l.noResults,
                icon: Icons.people_outline,
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, indent: 16, color: c.border),
              itemBuilder: (_, i) => _OperatorTile(operator: items[i]),
            );
          },
        ),
      ),
    );
  }
}

/// Null [existing] invites someone new: the same sheet, plus the credentials.
Future<void> _edit(
  BuildContext context,
  WidgetRef ref,
  Operator? existing,
) async {
  final saved = await showKomeroSheet<bool>(
    context,
    title: existing == null ? context.l.inviteOperator : existing.displayName,
    builder: (_) => _OperatorForm(existing: existing),
  );

  if (saved == true) ref.invalidate(operatorsProvider);
}

class _OperatorTile extends ConsumerStatefulWidget {
  const _OperatorTile({required this.operator});

  final Operator operator;

  @override
  ConsumerState<_OperatorTile> createState() => _OperatorTileState();
}

class _OperatorTileState extends ConsumerState<_OperatorTile> {
  bool _busy = false;

  Future<void> _run(
    Future<void> Function(OperatorRepository repo) action,
  ) async {
    setState(() => _busy = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      await action(ref.read(operatorRepositoryProvider));
      ref.invalidate(operatorsProvider);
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
    final op = widget.operator;

    final sub = op.isOwner
        ? l.fullAccess
        : l.permissionCount(op.permissions.length);

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      title: Row(
        children: [
          Flexible(
            child: Text(
              op.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: op.isActive ? c.text : c.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          StatusDot(
            label: op.isOwner ? l.roleOwner : l.roleMember,
            color: op.isOwner ? c.primary : c.textMuted,
          ),
          if (!op.isActive) ...[
            const SizedBox(width: 8),
            StatusDot(label: l.suspended, color: c.warning),
          ],
        ],
      ),
      subtitle: Text(
        '${op.email} · $sub',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: c.textMuted),
      ),
      trailing: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : MoreMenuButton(
              title: op.email,
              icon: Icons.more_vert,
              actions: [
                MenuAction(
                  label: l.permissions,
                  icon: Icons.tune_rounded,
                  onSelected: () => _edit(context, ref, op),
                ),
                MenuAction(
                  label: op.isActive ? l.suspend : l.reactivate,
                  icon: op.isActive
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                  onSelected: () => _run(
                    (repo) => repo.setActive(
                      userId: op.userId,
                      isActive: !op.isActive,
                    ),
                  ),
                ),
                MenuAction(
                  label: l.remove,
                  icon: Icons.person_remove_outlined,
                  destructive: true,
                  onSelected: () async {
                    final ok = await confirmSheet(
                      context,
                      title: l.removeOperator,
                      message: l.removeOperatorWarning(op.email),
                      confirmLabel: l.remove,
                      destructive: true,
                    );

                    if (ok) await _run((repo) => repo.remove(op.userId));
                  },
                ),
              ],
            ),
      onTap: () => _edit(context, ref, op),
    );
  }
}

/// Invite or re-permission one operator. Owner is a switch rather than a
/// permission: the backend treats it as "everything", and showing 30 ticked
/// boxes that cannot be unticked would be a lie.
class _OperatorForm extends ConsumerStatefulWidget {
  const _OperatorForm({required this.existing});

  final Operator? existing;

  @override
  ConsumerState<_OperatorForm> createState() => _OperatorFormState();
}

class _OperatorFormState extends ConsumerState<_OperatorForm> {
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  late bool _asOwner = widget.existing?.isOwner ?? false;
  late final Set<String> _selected = {...?widget.existing?.permissions};

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _email.text = widget.existing?.email ?? '';
    _username.text = widget.existing?.username ?? '';
  }

  @override
  void dispose() {
    _email.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _isNew => widget.existing == null;

  Future<void> _save() async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(operatorRepositoryProvider);

    setState(() => _busy = true);

    try {
      if (_isNew) {
        await repo.add(
          email: _email.text.trim(),
          password: _password.text,
          username: _username.text.trim().isEmpty
              ? null
              : _username.text.trim(),
          asOwner: _asOwner,
          permissions: _selected.toList(),
        );
      } else {
        await repo.setPermissions(
          userId: widget.existing!.userId,
          asOwner: _asOwner,
          permissions: _selected.toList(),
        );
      }

      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(l.saved)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final catalog = ref.watch(permissionCatalogProvider);
    final canSave = _isNew
        ? _email.text.trim().contains('@') && _password.text.length >= 6
        : true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isNew) ...[
          TextField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: l.email),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _username,
            enabled: !_busy,
            decoration: InputDecoration(labelText: l.nameOptional),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            enabled: !_busy,
            obscureText: true,
            decoration: InputDecoration(
              labelText: l.password,
              helperText: l.passwordHint,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.existing!.email,
              style: TextStyle(fontSize: 13, color: c.textMuted),
            ),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _asOwner,
          title: Text(
            l.roleOwner,
            style: TextStyle(fontSize: 14, color: c.text),
          ),
          subtitle: Text(
            l.ownerMeansEverything,
            style: TextStyle(fontSize: 11.5, color: c.textMuted),
          ),
          onChanged: _busy ? null : (v) => setState(() => _asOwner = v),
        ),
        if (!_asOwner) ...[
          const SizedBox(height: 8),
          Text(
            l.permissions,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          catalog.when(
            loading: () =>
                const SkeletonList(rows: 4, padding: EdgeInsets.zero),
            error: (e, _) => ErrorState(
              error: e,
              onRetry: () => ref.invalidate(permissionCatalogProvider),
            ),
            data: (keys) => Column(
              children: [
                for (final key in keys)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _selected.contains(key),
                    title: Text(
                      _label(key),
                      style: TextStyle(fontSize: 13, color: c.text),
                    ),
                    subtitle: Text(
                      key,
                      style: TextStyle(fontSize: 10.5, color: c.textMuted),
                    ),
                    onChanged: _busy
                        ? null
                        : (on) => setState(() {
                            if (on == true) {
                              _selected.add(key);
                            } else {
                              _selected.remove(key);
                            }
                          }),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
        FilledButton(
          onPressed: _busy || !canSave ? null : _save,
          child: Text(_isNew ? l.inviteOperator : l.save),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }

  /// `orders.manage` reads as "Orders · manage". The keys are the backend's
  /// vocabulary and are not translated — a made-up label per key would go
  /// stale the moment the server grows one.
  static String _label(String key) {
    final parts = key.split('.');
    final area = parts.first.replaceAll('_', ' ');
    final head = area.isEmpty ? key : area[0].toUpperCase() + area.substring(1);

    return parts.length < 2 ? head : '$head · ${parts[1]}';
  }
}
