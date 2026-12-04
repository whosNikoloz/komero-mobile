import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_localizations.dart';
import 'src/core/net/api_client.dart';
import 'src/core/prefs.dart';
import 'src/core/session.dart';
import 'src/core/theme/app_theme.dart';
import 'src/features/auth/welcome_screen.dart';
import 'src/features/shell/app_shell.dart';
import 'src/widgets/branding.dart';

void main() {
  runApp(const ProviderScope(child: KomeroApp()));
}

/// Needed to reach the navigator from the session listener below, which runs
/// above any route's context.
final _navigatorKey = GlobalKey<NavigatorState>();

class KomeroApp extends ConsumerWidget {
  const KomeroApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final session = ref.watch(sessionProvider);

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
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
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
      home: switch (session) {
        // Hold the splash until secure storage has been read, so a signed-in
        // operator never sees the login screen flash past on a cold start.
        Session(restored: false) => const _Splash(),
        Session(isAuthenticated: true) => const AppShell(),
        _ => const WelcomeScreen(),
      },
    );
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
