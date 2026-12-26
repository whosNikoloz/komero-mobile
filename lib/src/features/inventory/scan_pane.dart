import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';

/// What is printed on products and their boxes.
const kProductCodes = [
  BarcodeFormat.ean13,
  BarcodeFormat.ean8,
  BarcodeFormat.upcA,
  BarcodeFormat.upcE,
  BarcodeFormat.itf14,
  BarcodeFormat.code128,
  BarcodeFormat.code39,
  BarcodeFormat.qrCode,
];

/// The strip of camera above a list of scans, with what went wrong under it.
class ScanPane extends StatelessWidget {
  const ScanPane({
    super.key,
    required this.controller,
    required this.onDetect,
    required this.busy,
    required this.error,
  });

  final MobileScannerController controller;
  final void Function(BarcodeCapture capture) onDetect;
  final bool busy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return SizedBox(
      height: 190,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: Colors.black,
            child: MobileScanner(
              controller: controller,
              onDetect: onDetect,
              errorBuilder: (context, failure) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    failure.errorCode == MobileScannerErrorCode.permissionDenied
                        ? l.cameraPermissionNeeded
                        : l.somethingWentWrong,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 210,
              height: 110,
              decoration: BoxDecoration(
                // Theme exception, as in the scanner: this sits over a
                // live camera feed, so the contrast has to hold against
                // whatever the lens is pointed at.
                border: Border.all(color: Colors.white70, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (busy)
            const Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (error case final message?)
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: c.error,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  message,
                  style: TextStyle(
                    color: c.onOverlay,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Turns camera frames into scans, where one scan is one unit.
///
/// The camera reports a box many times a second for as long as it is in view.
/// A code counts when it appears, and again only after it has been out of view
/// for [away]: holding a box still is one unit, showing it again is two.
// ponytail: 1.2 s is a guess about how long a shaky hand loses the code; raise
// it if held boxes count twice, lower it if fast scanning skips units.
class ScanGate {
  ScanGate({this.away = const Duration(milliseconds: 1200)});

  final Duration away;
  final _seen = <String, DateTime>{};

  bool accepts(String code, DateTime now) {
    final last = _seen[code];

    _seen[code] = now;

    return last == null || now.difference(last) >= away;
  }
}
