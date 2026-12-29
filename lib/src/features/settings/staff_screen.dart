import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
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
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';

final operatorsProvider = FutureProvider<List<Operator>>(
  (ref) => ref.watch(operatorRepositoryProvider).list(),
);

/// The store's permission templates. They are made and changed on the web; the
/// app only gives one to an operator.
final permissionTemplatesProvider = FutureProvider<List<PermissionTemplate>>(
  (ref) => ref.watch(operatorRepositoryProvider).templates(),
);

/// Who else can sign in to this store, and what each of them may do. The
/// backend refuses giving more than the operator holds themselves.
class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.c;
    final canView = ref.allowed(Perm.usersView);


    if (!canView) {
      return AppScaffold(
        title: l.staff,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              l.permissionDenied,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: c.textMuted),
            ),
          ),
        ),
      );
    }

    final operators = ref.watch(operatorsProvider);

    return AppScaffold(
      title: l.staff,
      actions: [
        if (ref.allowed(Perm.usersManage))
        IconButton(
          tooltip: l.addNew,
          onPressed: () => _edit(context, ref, null),
          icon: const Icon(LucideIcons.user_plus),
        ),
        const SizedBox(width: 4),
      ],
      body: PullRefresh(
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
                icon: LucideIcons.users,
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, indent: 20, color: c.border),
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

    final sub = op.isOwner ? l.fullAccess : op.templateName ?? l.fullAccess;
    final canManage = ref.allowed(Perm.usersManage);

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
      title: Row(
        children: [
          Flexible(
            child: Text(
              op.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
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
        style: TextStyle(fontSize: 13, color: c.textMuted),
      ),
      trailing: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : !canManage
          ? null
          : MoreMenuButton(
              title: op.email,
              icon: LucideIcons.ellipsis_vertical,
              actions: [
                MenuAction(
                  label: l.permissions,
                  icon: LucideIcons.sliders_horizontal,
                  onSelected: () => _edit(context, ref, op),
                ),
                MenuAction(
                  label: op.isActive ? l.suspend : l.reactivate,
                  icon: op.isActive
                      ? LucideIcons.circle_pause
                      : LucideIcons.circle_play,
                  onSelected: () => _run(
                    (repo) => repo.setActive(
                      userId: op.userId,
                      isActive: !op.isActive,
                    ),
                  ),
                ),
                MenuAction(
                  label: l.remove,
                  icon: LucideIcons.user_minus,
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
      onTap: canManage ? () => _edit(context, ref, op) : null,
    );
  }
}

/// Invite one operator, or change what they may do. Owner is a switch rather
/// than a template: the backend treats it as "everything".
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
  /// A template id, [_full], or '' while nothing is chosen for a new operator.
  late String _access = widget.existing == null
      ? ''
      : widget.existing!.templateId ?? _full;

  static const _full = 'full';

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
          templateId: _access == _full ? null : _access,
        );
      } else {
        await repo.setAccess(
          userId: widget.existing!.userId,
          asOwner: _asOwner,
          templateId: _access == _full ? null : _access,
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
    final templates = ref.watch(permissionTemplatesProvider);
    final me = ref.watch(meProvider).value;
    final canSave =
        (_asOwner || _access.isNotEmpty) &&
        (!_isNew ||
            _email.text.trim().contains('@') && _password.text.length >= 6);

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
              style: TextStyle(fontSize: 14, color: c.textMuted),
            ),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _asOwner,
          title: Text(
            l.roleOwner,
            style: TextStyle(fontSize: 15, color: c.text),
          ),
          subtitle: Text(
            l.ownerMeansEverything,
            style: TextStyle(fontSize: 12, color: c.textMuted),
          ),
          onChanged: ticked(_busy || !(me?.canMakeOwner ?? false)
              ? null
              : (v) => setState(() => _asOwner = v)),
        ),
        if (!_asOwner) ...[
          const SizedBox(height: 8),
          templates.when(
            loading: () =>
                const SkeletonList(rows: 1, padding: EdgeInsets.zero),
            error: (e, _) => ErrorState(
              error: e,
              onRetry: () => ref.invalidate(permissionTemplatesProvider),
            ),
            data: (items) => SelectField<String>(
              label: l.permissions,
              value: _access,
              options: [
                SelectOption(value: _full, label: l.fullAccess),
                for (final t in items)
                  SelectOption(value: t.id, label: t.name),
              ],
              onChanged: _busy ? null : (v) => setState(() => _access = v),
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

}
