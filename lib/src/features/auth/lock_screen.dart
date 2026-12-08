import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_lock.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../widgets/branding.dart';

/// What is in front of the app while it is locked.
///
/// Deliberately bare: the mark, one line, one button. Anything else here —
/// the store name, today's takings, a notification count — is the thing the
/// lock exists to cover.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _asking = false;

  @override
  void initState() {
    super.initState();

    // Prompt straight away: an operator who just opened the app has already
    // said what they want, and making them tap Unlock first is a tap that
    // asks nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (_asking) return;

    setState(() => _asking = true);

    await ref.read(lockProvider.notifier).authenticate();

    if (mounted) setState(() => _asking = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Scaffold(
      backgroundColor: c.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const KomeroLogo(size: 64),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_rounded, size: 15, color: c.textMuted),
                  const SizedBox(width: 7),
                  Text(
                    l.appLocked,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                // Disabled while the system sheet is up, so a second tap does
                // not stack a second prompt behind the first.
                onPressed: _asking ? null : _ask,
                icon: const Icon(Icons.fingerprint_rounded, size: 20),
                label: Text(l.unlock),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
