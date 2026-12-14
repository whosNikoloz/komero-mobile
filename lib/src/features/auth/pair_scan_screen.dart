import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/net/api_client.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/pairing.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';

/// Signing in by pointing the camera at the QR in the store's admin panel
/// (Settings → Komero app), instead of typing an email and password on a phone.
///
/// The code is a one-use capability, not a credential: see [PairingCode]. What
/// lands here is the admin's own session, so the phone operates the store as
/// them and with their permissions — which is why the admin screen says so, and
/// why the code is spent the moment this screen uses it.
class PairScanScreen extends ConsumerStatefulWidget {
  const PairScanScreen({super.key});

  @override
  ConsumerState<PairScanScreen> createState() => _PairScanScreenState();
}

class _PairScanScreenState extends ConsumerState<PairScanScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;

    final raw = capture.barcodes.firstOrNull?.rawValue;
    final pairing = raw == null ? null : PairingCode.parse(raw);
    final l = context.l;

    if (pairing == null) {
      // A product barcode or someone else's QR: say so and keep scanning,
      // rather than failing the screen.
      setState(() => _error = l.pairNotASignInCode);

      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final session = ref.read(sessionProvider.notifier);
    final auth = ref.read(authRepositoryProvider);

    try {
      final claimed = await claimPairing(pairing);

      // Asked with the token and store passed by hand, before either reaches
      // the session: the moment a token lands there, main.dart swaps the root
      // and this screen is gone, so a failed check afterwards would sign out
      // from a screen that no longer exists. Same reason as the typed sign-in.
      final me = await auth.me(
        headers: {
          'Authorization': 'Bearer ${claimed.token}',
          'X-Client-Domain': claimed.domain,
        },
      );

      if (me.tenant == null && !me.isPlatformAdmin) {
        if (mounted) setState(() => _error = l.notAMember);

        return;
      }

      await _controller.stop();

      await session.signIn(
        token: claimed.token,
        domain: claimed.domain,
        email: me.email,
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = switch (e) {
          // The one-use code is gone: expired, or another phone got there
          // first. Either way the fix is a fresh code on the admin screen.
          _ when e.status == 404 => l.pairCodeExpired,
          _ when e.status == 401 => l.invalidCredentials,
          _ => e.message,
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(l.pairTitle),
        actions: [
          IconButton(
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(Icons.flashlight_on_outlined),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  error.errorCode == MobileScannerErrorCode.permissionDenied
                      ? l.cameraPermissionNeeded
                      : l.somethingWentWrong,
                  textAlign: TextAlign.center,
                  // Theme exception, as in the barcode scanner: this sits over
                  // a live camera feed, not over an app surface.
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          // Reticle. Square, because a QR is.
          Center(
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white70, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
              child: Text(
                l.pairSubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
          if (_busy) const Center(child: CircularProgressIndicator(color: Colors.white)),
          if (_error != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                margin: const EdgeInsets.all(20),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: c.error.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // White on the error fill, like the barcode scanner's
                    // banner: both sit over the camera, not over a surface.
                    const Icon(Icons.error_outline, size: 18, color: Colors.white),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The way onto [PairScanScreen] from the sign-in form.
class PairScanButton extends StatelessWidget {
  const PairScanButton({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: enabled
          ? () {
              HapticFeedback.lightImpact();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PairScanScreen()),
              );
            }
          : null,
      icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
      label: Text(context.l.pairScanAction),
    );
  }
}
