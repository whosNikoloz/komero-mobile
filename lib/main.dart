import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_localizations.dart';
import 'src/core/app_lock.dart';
import 'src/core/home_widgets.dart';
import 'src/core/net/api_client.dart';
import 'src/core/net/offline_queue.dart';
import 'src/core/prefs.dart';
import 'src/core/session.dart';
import 'src/core/theme/app_theme.dart';
import 'src/features/auth/lock_screen.dart';
import 'src/features/auth/pair_link.dart';
import 'src/features/auth/welcome_screen.dart';
import 'src/features/shell/app_shell.dart';
import 'src/widgets/offline_banner.dart';
import 'src/widgets/branding.dart';
import 'src/widgets/press.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Decode the mark before the first frame. The splash and the lock screen are
  // both just that mark on the background colour, so until it lands they are a
  // blank white (or navy) screen — which is exactly what the wait for Face ID
  // used to look like.
  const AssetImage('assets/brand/komero-logo.png').resolve(ImageConfiguration.empty);

  // Whatever an operator wrote without a signal, still waiting from last
  // time. Read before the first frame so the banner is right immediately.
  unawaited(OfflineQueue.restore());

  // Handlers first, synchronously: they queue into Crashlytics and start
  // reporting the moment the SDK is up, so arming them costs nothing and
  // waiting for the SDK before the first frame cost a visible pause.
  runApp(const ProviderScope(retry: _retry, child: KomeroApp()));

  unawaited(_startCrashReporting());
}

/// When a failed load is tried again on its own. Riverpod's default goes on
/// for ten tries (about 40 s), which with [AsyncView] treating a retry as
/// loading would leave a dead connection on bones for that long. Three quick
/// tries cover the cold-start blip; anything the server actually refused
/// (a 4xx) will not change by asking again, so it shows at once.
Duration? _retry(int retryCount, Object error) {
  if (retryCount >= 3) return null;
  if (error is Error) return null;
  if (error is ApiException && error.status >= 400 && error.status < 500) {
    return null;
  }

  return Duration(milliseconds: 300 * (1 << retryCount));
}

/// Crashes on a merchant's phone, in a shop, three countries away, were
/// previously known only to the merchant — and they report "it closed".
///
/// Firebase is already a dependency for push, and
/// [PushService] initialises it too; `initializeApp` is idempotent, so doing
/// it here as well simply means crash reporting is armed before the first
/// widget builds instead of after the first frame.
///
/// Wrapped in a try: the platform config is absent on a fresh checkout, and
/// an app that will not start without a Firebase project is worse than one
/// with no crash reports.
Future<void> _startCrashReporting() async {
  try {
    await Firebase.initializeApp();

    final crashlytics = FirebaseCrashlytics.instance;

    // Debug builds would otherwise fill the dashboard with crashes from
    // whoever is writing the code that day.
    await crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);

    FlutterError.onError = crashlytics.recordFlutterFatalError;

    // Everything outside the widget tree: an unawaited future, a platform
    // channel, an isolate.
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);

      return true;
    };
  } catch (e) {
    debugPrint('[crash] reporting unavailable: $e');
  }
}

/// Needed to reach the navigator from the session listener below, which runs
/// above any route's context.
final _navigatorKey = GlobalKey<NavigatorState>();

/// The phone's own font size is followed up to here. Past it the dense rows
/// (stock, orders) stop fitting a phone and start losing numbers.
const kMaxTextScale = 1.3;

class KomeroApp extends ConsumerWidget {
  const KomeroApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final session = ref.watch(sessionProvider);

    ref.watch(homeWidgetSyncProvider);

    // Every cached page of store data hangs off apiProvider — the repositories
    // watch it, and the screens' providers watch the repositories. Dropping it
    // when the token or the store changes therefore drops the whole tree in one
    // call, so signing out of one store and into another never shows the first
    // store's products, orders or stock. Doing it here rather than in
    // SessionController covers all three ways a session ends: sign-in,
    // sign-out, and a 401 from the interceptor.
    ref.listen(sessionProvider, (prev, next) {
      if (prev?.token == next.token && prev?.domain == next.domain) return;

      ref.invalidate(apiProvider);

      // `home` below swaps with the session, but only the bottom of the stack
      // is `home` — anything pushed on top of it stays put. Signing in from
      // the pushed login screen would leave that screen covering the app, and
      // a 401 while an order was open would leave that order covering the
      // welcome screen. Clearing to the root is what makes the swap visible.
      //
      // Only when `home` has actually swapped, though. The login screen sets
      // the store on the session *before* sending the credentials, because
      // the login request is tenant-scoped by X-Client-Domain — and on a
      // fresh install that is a change of domain, which popped the operator
      // off the login screen mid-submit and back to the welcome page. The
      // second attempt worked only because the domain was unchanged by then.
      if (prev?.isAuthenticated != next.isAuthenticated) {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    });

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Komero',
      debugShowCheckedModeBanner: false,
      theme: komeroLightTheme,
      darkTheme: komeroDarkTheme,
      themeMode: prefs.themeMode,
      locale: prefs.locale,
      supportedLocales: kSupportedLocales,
      localizationsDelegates: const [
        L.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: kMaxTextScale,
        child: TickMessenger(child: OfflineBanner(child: child!)),
      ),
      // Outside the gate, so a sign-in link that arrives while the app is
      // locked is held rather than lost; inside it, PairSignInOverlay is what
      // actually spends the code, which keeps that behind the lock.
      home: PairLinkListener(
        child: _Gate(
          child: PairSignInOverlay(
            child: switch (session) {
              // Hold the splash until secure storage has been read, so a
              // signed-in operator never sees the login screen flash past on a
              // cold start.
              Session(restored: false) => const _Splash(),
              Session(isAuthenticated: true) => const AppShell(),
              _ => const WelcomeScreen(),
            },
          ),
        ),
      ),
    );
  }
}

/// Puts [LockScreen] in front of everything when the app is locked, and
/// drives the lock off the app's lifecycle.
///
/// Above the navigator on purpose: a lock that a pushed route could sit on top
/// of is not a lock. It covers the splash too, so the moment of the token
/// being read out of the keychain is never visible unlocked.
class _Gate extends ConsumerStatefulWidget {
  const _Gate({required this.child});

  final Widget child;

  @override
  ConsumerState<_Gate> createState() => _GateState();
}

class _GateState extends ConsumerState<_Gate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(lockProvider.notifier);

    switch (state) {
      // `inactive` covers the app switcher and a notification shade pulled
      // down over the app, which is where a shoulder-surfer looks first.
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        lock.onBackgrounded();
      case AppLifecycleState.resumed:
        lock.onResumed();
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(lockProvider);

    // Until the preference has been read it is not known whether this app
    // should be locked — so it shows the same mark the session restore shows,
    // rather than a frame of the dashboard it may be about to cover.
    if (!lock.restored) return const _Splash();

    return lock.locked ? const LockScreen() : widget.child;
  }
}

/// Held for the few milliseconds it takes to read the token out of the
/// keychain. A spinner under the mark made that read look like a wait; the
/// mark breathing on its own looks like an app opening, which is what it is.
class _Splash extends StatefulWidget {
  const _Splash();

  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reduced motion, and widget tests, get a still mark: a repeating
    // animation means pumpAndSettle never returns.
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }

    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: Tween<double>(begin: 1, end: 0.45).animate(
            CurvedAnimation(parent: _breath, curve: Curves.easeInOut),
          ),
          child: const KomeroLogo(size: 72),
        ),
      ),
    );
  }
}
