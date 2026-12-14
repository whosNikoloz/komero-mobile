import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_lock.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../widgets/branding.dart';
import 'pin_pad.dart';

/// What is in front of the app while it is locked.
///
/// Deliberately bare: the mark, one line, one button — or the PIN pad when
/// an app PIN was set as the Face ID fallback. Anything else here —
/// the store name, today's takings, a notification count — is the thing the
/// lock exists to cover.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _pad = GlobalKey<PinPadState>();

  bool _asking = false;
  bool _deviceAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    // Prompt straight away: an operator who just opened the app has already
    // said what they want, and making them tap Unlock first is a tap that
    // asks nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _deviceAvailable = await ref.read(lockProvider.notifier).isAvailable();

      if (!mounted) return;

      setState(() {});

      if (_deviceAvailable) _ask();
    });
  }

  Future<void> _ask() async {
    if (_asking) return;

    setState(() => _asking = true);

    await ref.read(lockProvider.notifier).authenticate();

    if (mounted) setState(() => _asking = false);
  }

  Future<void> _onPin(String pin) async {
    final lock = ref.read(lockProvider.notifier);
    final ok = await lock.unlockWithPin(pin);

    if (!mounted || ok) return;

    HapticFeedback.heavyImpact();

    final until = lock.pinLockedUntil;
    final l = context.l;

    setState(() {
      _error = until != null && DateTime.now().isBefore(until)
          ? l.pinTooMany(until.difference(DateTime.now()).inSeconds + 1)
          : l.pinWrong;
    });
    _pad.currentState?.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final hasPin = ref.watch(lockProvider.select((s) => s.hasPin));

    final faceIdButton = _deviceAvailable
        ? IconButton(
            // Disabled while the system sheet is up, so a second tap does
            // not stack a second prompt behind the first.
            onPressed: _asking ? null : _ask,
            icon: Icon(Icons.face_rounded, size: 30, color: c.text),
            tooltip: l.unlock,
          )
        : null;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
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
                      hasPin ? l.pinEnter : l.appLocked,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
                if (hasPin) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 18,
                    child: Text(
                      _error ?? '',
                      style: TextStyle(fontSize: 13, color: c.error),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PinPad(key: _pad, onComplete: _onPin, extraKey: faceIdButton),
                ] else ...[
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: _asking ? null : _ask,
                    icon: const Icon(Icons.fingerprint_rounded, size: 20),
                    label: Text(l.unlock),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
