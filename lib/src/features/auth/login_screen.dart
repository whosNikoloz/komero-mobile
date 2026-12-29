import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/net/api_client.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../widgets/branding.dart';
import '../../widgets/language_picker.dart';
import '../../widgets/sheet.dart';
import 'pair_scan_screen.dart';
import '../../widgets/press.dart';

/// Email and password, nothing else — the same contract the web hub signs in
/// with. `POST /User/login` is a platform-level call (`MAIN: 1`), the JWT it
/// returns is tenant-agnostic, and `GET /Tenant` then says which stores the
/// account can open. So the operator never types their own store address:
/// one store opens straight away, several are offered as a list.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  bool _obscure = true;
  bool _remember = true;
  String? _error;

  @override
  void initState() {
    super.initState();

    // Pre-fill from the last session so a signed-out operator only retypes the
    // password.
    _email.text = ref.read(sessionProvider).email ?? '';

    _restorePassword();
  }

  /// Secure storage is async, so the saved password lands a frame or two after
  /// the form is built rather than with it.
  Future<void> _restorePassword() async {
    final saved = await ref.read(sessionProvider.notifier).rememberedPassword();

    if (!mounted || saved == null || saved.isEmpty) return;

    setState(() => _password.text = saved);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    final l = context.l;
    // Read across the awaits below, so a screen that goes away mid-submit
    // cannot turn into "Using ref when a widget has been unmounted".
    final session = ref.read(sessionProvider.notifier);
    final auth = ref.read(authRepositoryProvider);

    try {
      final result = await auth.login(
        email: _email.text.trim(),
        password: _password.text,
      );

      // Asked with the token passed by hand, BEFORE it reaches the session:
      // the moment a token lands on the session, main.dart swaps the root to
      // the shell and this screen is gone, so a failure after that signed out
      // from a screen that no longer existed and left the operator back on
      // the welcome page with no message.
      final stores = await auth.myStores(token: result.token);

      if (stores.isEmpty) {
        if (mounted) setState(() => _error = l.notAMember);

        return;
      }

      final domain = stores.length == 1
          ? stores.single.domain
          : await _pickStore(stores);

      // Backed out of the list: not an error, just no store chosen.
      if (domain == null) return;

      await session.signIn(
        token: result.token,
        domain: domain,
        email: result.email,
      );

      await session.setRememberedPassword(_remember ? _password.text : null);
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = switch (e) {
          _ when e.status == 401 => l.invalidCredentials,
          _ when e.status == 404 => l.notAMember,
          _ => e.message,
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Which store to open, when the account has more than one. Returns null if
  /// the operator dismissed the sheet.
  Future<String?> _pickStore(List<StoreRow> stores) async {
    if (!mounted) return null;

    return showKomeroSheet<String>(
      context,
      title: context.l.switchStore,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final store in stores)
            ListTile(
              leading: Icon(
                LucideIcons.store,
                color: context.c.textMuted,
              ),
              title: Text(store.displayName),
              subtitle: Text(store.domain),
              onTap: () => Navigator.of(sheetContext).pop(store.domain),
            ),
        ],
      ),
    );
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    final l = context.l;

    if (email.isEmpty) {
      setState(() => _error = l.enterEmail);

      return;
    }

    setState(() => _busy = true);

    try {
      await ref.read(authRepositoryProvider).forgotPassword(email);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.resetLinkSent)));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The language control belongs here, not only in
                    // settings: an operator who cannot read the form cannot
                    // reach settings to fix it.
                    Row(
                      children: [
                        // Reached by a push from the welcome screen, so it
                        // needs its own way back — there is no app bar here.
                        if (Navigator.of(context).canPop())
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(LucideIcons.arrow_left),
                          )
                        else
                          const KomeroLogo(size: 52),
                        const Spacer(),
                        const LanguageButton(),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      l.loginTitle,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.loginSubtitle,
                      style: TextStyle(fontSize: 15, color: c.textMuted),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _email,
                      autocorrect: false,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: l.email,
                        prefixIcon: const Icon(LucideIcons.at_sign),
                      ),
                      validator: (v) =>
                          (v == null || !v.contains('@')) ? l.enterEmail : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _busy ? null : _submit(),
                      decoration: InputDecoration(
                        labelText: l.password,
                        prefixIcon: const Icon(LucideIcons.lock),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? LucideIcons.eye
                                : LucideIcons.eye_off,
                          ),
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? l.enterPassword : null,
                    ),
                    SwitchListTile(
                      value: _remember,
                      onChanged: ticked(_busy
                          ? null
                          : (v) => setState(() => _remember = v)),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l.rememberMe,
                        style: TextStyle(fontSize: 15, color: c.textSecondary),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: c.error.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.circle_exclamation_point, size: 18, color: c.error),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(color: c.error, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              _submit();
                            },
                      child: _busy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.primaryForeground,
                              ),
                            )
                          : Text(l.signIn),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy ? null : _forgotPassword,
                      child: Text(l.forgotPassword),
                    ),
                    const SizedBox(height: 8),
                    // The whole point of the QR is not typing a password on a
                    // phone, so the way to it has to be on the form itself.
                    PairScanButton(enabled: !_busy),
                    const SizedBox(height: 24),
                    const KomeroByline(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
