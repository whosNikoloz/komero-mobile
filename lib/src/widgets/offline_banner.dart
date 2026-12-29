import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../core/net/api_client.dart';
import '../core/theme/tokens.dart';
import '../l10n_ext.dart';

/// Says the app is offline, above every screen, for as long as it is: what is
/// on screen may be the copy from the last time there was a signal.
///
/// While it shows it keeps asking for the server, so it goes away by itself.
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key, required this.child, this.ping});

  final Widget child;

  /// Asks for the server; [KomeroApi.ping] unless a test says otherwise.
  final Future<void> Function()? ping;

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    KomeroApi.offline.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    KomeroApi.offline.removeListener(_changed);
    _timer?.cancel();
    super.dispose();
  }

  void _changed() {
    _timer?.cancel();

    if (KomeroApi.offline.value) {
      _timer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => (widget.ping ?? KomeroApi.ping)(),
      );
    }

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final media = MediaQuery.of(context);
    final offline = KomeroApi.offline.value;

    // The same tree either way: the whole app is the child, and it must not
    // start over when the signal goes.
    return Column(
      children: [
        if (offline)
          AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light,
            child: Material(
              // Inverted, so it reads as a notice in both themes.
              color: c.text,
              child: Semantics(
                liveRegion: true,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    media.padding.top + 6,
                    16,
                    7,
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.wifi_off, size: 15, color: c.card),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.l.offlineBanner,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.card,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else
          const SizedBox.shrink(),
        Expanded(
          child: MediaQuery(
            data: offline ? media.removePadding(removeTop: true) : media,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
