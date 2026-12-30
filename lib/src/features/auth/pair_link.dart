import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/home_widgets.dart';
import '../../core/net/api_client.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../data/pairing.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../shell/app_route.dart';

/// Signing in from a sign-in QR the operator scanned with the **phone's own
/// camera**, rather than from inside this app's scanner.
///
/// The admin panel's QR is an https link on Komero's host, which iOS and
/// Android verify against the association files published there and then hand
/// to this app directly (`/pair*`, see the manifest and the entitlements). So
/// the camera app opens Komero straight into the store, with no browser in
/// between and nothing typed.
///
/// Two pieces, deliberately split:
///
///  - [PairLinkListener] sits **above** the app lock, so a link that arrives
///    while the phone is locked is kept rather than dropped — the stream has no
///    backlog, an unsubscribed moment loses the event for good;
///  - [PairSignInOverlay] sits **below** it and is what actually claims the
///    code. A link must never sign anybody in over a locked screen.

/// A scanned link waiting to be acted on. Set by the listener, consumed —
/// exactly once — by the overlay.
class PendingPairing extends Notifier<PairingCode?> {
  @override
  PairingCode? build() => null;

  void set(PairingCode? pairing) => state = pairing;
}

final pendingPairingProvider = NotifierProvider<PendingPairing, PairingCode?>(
  PendingPairing.new,
);

/// Whether the store accepted the session. [PairSignInOutcome.notAMember] is a
/// successful claim of a code for an account that is not an operator of that
/// store, which is not an error to retry.
enum PairSignInOutcome { signedIn, notAMember }

/// Claim → verify → keep, the one sequence both ways in share.
///
/// `User/me` is asked with the token passed by hand, before it reaches the
/// session: the moment a token lands there, `main.dart` swaps the root, so a
/// failed check afterwards would be signing out from a screen that no longer
/// exists. [onVerified] is the caller's chance to stop a camera before that
/// swap happens.
///
/// Throws [ApiException] — 404 for a code already spent or expired.
Future<PairSignInOutcome> signInWithPairing(
  WidgetRef ref,
  PairingCode pairing, {
  Future<void> Function()? onVerified,
}) async {
  final session = ref.read(sessionProvider.notifier);
  final auth = ref.read(authRepositoryProvider);

  final claimed = await claimPairing(pairing);

  final me = await auth.me(
    headers: {
      'Authorization': 'Bearer ${claimed.token}',
      'X-Client-Domain': claimed.domain,
    },
  );

  if (me.tenant == null && !me.isPlatformAdmin) return PairSignInOutcome.notAMember;

  await onVerified?.call();

  await session.signIn(
    token: claimed.token,
    domain: claimed.domain,
    email: me.email,
  );

  return PairSignInOutcome.signedIn;
}

/// Holds the incoming-link subscription for the life of the app.
class PairLinkListener extends ConsumerStatefulWidget {
  const PairLinkListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PairLinkListener> createState() => _PairLinkListenerState();
}

class _PairLinkListenerState extends ConsumerState<PairLinkListener> {
  StreamSubscription<Uri>? _sub;

  @override
  void initState() {
    super.initState();
    _listen();
    HomeWidgets.onRoute(_takeRoute);
    _takeRoute();
  }

  /// A Control Center button leaves its screen with the native side, which
  /// may have it before this app was up to hear about it.
  Future<void> _takeRoute() async {
    final route = await HomeWidgets.takeRoute();

    if (route != null && mounted) _onLink(Uri.parse(route));
  }

  Future<void> _listen() async {
    final links = AppLinks();

    // The stream carries the cold-start link too, so there is no separate
    // `getInitialLink` call to race with it.
    _sub = links.uriLinkStream.listen(_onLink, onError: (_) {});
  }

  void _onLink(Uri uri) {
    final route = AppRoute.parse(uri);

    if (route != null) {
      ref.read(pendingRouteProvider.notifier).set(route);

      return;
    }

    final pairing = PairingCode.parse(uri.toString());

    // Any other link the app is registered for simply is not a sign-in: it is
    // not this widget's business, and dropping it here is correct.
    if (pairing == null) return;

    ref.read(pendingPairingProvider.notifier).set(pairing);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Shows the sign-in a scanned link started, and is the only thing that claims
/// the code. Rendered under the app lock and under the splash, so a code is
/// never spent on a screen the operator has not unlocked.
class PairSignInOverlay extends ConsumerStatefulWidget {
  const PairSignInOverlay({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PairSignInOverlay> createState() => _PairSignInOverlayState();
}

class _PairSignInOverlayState extends ConsumerState<PairSignInOverlay> {
  bool _busy = false;
  String? _error;

  Future<void> _run(PairingCode pairing) async {
    // Cleared before the work, not after: a code is spent by being presented,
    // so a rebuild must never start a second attempt on the same one.
    ref.read(pendingPairingProvider.notifier).set(null);

    setState(() {
      _busy = true;
      _error = null;
    });

    final l = context.l;

    try {
      final outcome = await signInWithPairing(ref, pairing);

      if (outcome == PairSignInOutcome.notAMember && mounted) {
        setState(() => _error = l.notAMember);
      }
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = switch (e) {
          // Expired, already used, or another phone got there first. Either
          // way the fix is a fresh code in the admin panel.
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
    final pending = ref.watch(pendingPairingProvider);

    // A link that arrived while this was busy, or while the phone was locked,
    // is picked up on the next frame rather than inside build.
    if (pending != null && !_busy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _run(pending);
      });
    }

    if (!_busy && _error == null) return widget.child;

    final c = context.c;
    final l = context.l;

    return Stack(
      children: [
        widget.child,
        // Opaque, not translucent: this is a sign-in, and what is behind it is
        // either the welcome screen or another store's dashboard.
        Positioned.fill(
          child: ColoredBox(
            color: c.surface,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_busy) ...[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 20),
                      Text(l.pairSigningIn, style: TextStyle(color: c.textSecondary)),
                    ] else ...[
                      Icon(LucideIcons.circle_exclamation_point, color: c.error, size: 32),
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.text),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () => setState(() => _error = null),
                        child: Text(l.close),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
