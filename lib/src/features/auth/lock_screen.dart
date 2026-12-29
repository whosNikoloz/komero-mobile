import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_lock.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../widgets/branding.dart';
import '../../widgets/sheet.dart';
import 'pin_pad.dart';

/// What is in front of the app while it is locked.
///
/// Deliberately bare: the mark, one line, one button — or the PIN pad when
/// an app PIN was set as the Face ID fallback. Anything else here —
/// the store name, today's takings, a notification count — is the thing the
/// lock exists to cover.
///
/// There is always a way off this screen, including when neither Face ID nor
/// the PIN can be used: signing out. A phone restored from a backup without its
/// keychain, or one whose owner removed the device passcode after turning the
/// lock on, has nothing left to unlock with, and a till nobody can open is a
/// shop that cannot trade. Signing out is safe to offer because it *destroys*
/// what the lock guards rather than revealing it — whoever took the phone is
/// left needing the password or a fresh QR, which is the point.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _pad = GlobalKey<PinPadState>();

  /// True from the first frame, not from the moment the system sheet opens.
  ///
  /// The prompt is asked for in the first post-frame callback and iOS can put
  /// its sheet up before anything of this screen is on display — so whatever
  /// this screen paints first is what the operator sees behind Face ID, and
  /// for the whole of it. Starting in the asking state means that is the mark
  /// and "Checking…", rather than a bare background with an Unlock button
  /// about to be covered.
  bool _asking = true;
  bool _deviceAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    // Prompt straight away: an operator who just opened the app has already
    // said what they want, and making them tap Unlock first is a tap that
    // asks nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Bounded, because the whole screen now waits on this answer: asking the
      // platform whether it has a biometric at all can sit unanswered on a cold
      // start, and a spinner with no way out is worse than offering the button
      // a moment early.
      final available = await ref
          .read(lockProvider.notifier)
          .isAvailable()
          .timeout(const Duration(seconds: 5), onTimeout: () => false);

      if (!mounted) return;

      setState(() {
        _deviceAvailable = available;
        // No biometric and no device passcode: there is nothing to wait for,
        // so the spinner must not sit there suggesting otherwise.
        if (!available) _asking = false;
      });

      if (available) _ask();
    });
  }

  Future<void> _ask() async {
    setState(() => _asking = true);

    final ok = await ref.read(lockProvider.notifier).authenticate();

    // Left standing on success. The unlock swaps this whole screen out a frame
    // later; dropping back to the button first would flash it for that frame,
    // which is the blink that made the unlock look like a blank screen.
    if (mounted && !ok) setState(() => _asking = false);
  }

  /// The way in when there is no way in. Takes the lock off with the session:
  /// leaving it armed would put this same screen in front of the welcome page,
  /// with the same nothing to unlock it.
  Future<void> _signOut() async {
    final l = context.l;

    final confirmed = await confirmSheet(
      context,
      title: l.signOutConfirm,
      message: l.lockSignOutExplain,
      confirmLabel: l.signOut,
      destructive: true,
    );

    if (!confirmed || !mounted) return;

    await ref.read(lockProvider.notifier).disable();
    await ref.read(sessionProvider.notifier).signOut();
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
            icon: Icon(LucideIcons.scan_face, size: 30, color: c.text),
            tooltip: l.unlock,
          )
        : null;

    // One row, two states: it says what is being waited for instead of leaving
    // a disabled button to imply it. Same height either way, so the prompt
    // returning does not shift the mark above it.
    final status = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_asking)
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.textMuted),
          )
        else
          Icon(LucideIcons.lock, size: 15, color: c.textMuted),
        const SizedBox(width: 7),
        Text(
          _asking
              ? l.unlocking
              : hasPin
                  ? l.pinEnter
                  : l.appLocked,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: c.textMuted,
          ),
        ),
      ],
    );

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
                status,
                if (hasPin) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 18,
                    child: Text(
                      _error ?? '',
                      style: TextStyle(fontSize: 14, color: c.error),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PinPad(key: _pad, onComplete: _onPin, extraKey: faceIdButton),
                ] else if (_deviceAvailable && !_asking) ...[
                  // Only once there is a decision to make. While the sheet is
                  // up, the status row above is the whole screen — and with no
                  // biometric on the phone there is nothing for it to prompt.
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: _ask,
                    icon: const Icon(LucideIcons.fingerprint_pattern, size: 20),
                    label: Text(l.unlock),
                  ),
                ],
                if (!_asking) ...[
                  if (!_deviceAvailable && !hasPin) ...[
                    // The dead end, named. Without this the operator is staring
                    // at a lock with no field, no button and no explanation.
                    const SizedBox(height: 22),
                    Text(
                      l.lockNoWayIn,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, height: 1.4, color: c.textMuted),
                    ),
                    const SizedBox(height: 4),
                  ] else
                    const SizedBox(height: 10),
                  TextButton(onPressed: _signOut, child: Text(l.signOut)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
