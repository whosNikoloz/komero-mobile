import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../core/app_lock.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';

/// Dots and a number pad. Calls [onComplete] once [LockController.pinLength]
/// digits are in; the parent clears it with [PinPadState.clear] through a
/// GlobalKey.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.onComplete,
    this.enabled = true,
    this.extraKey,
  });

  final ValueChanged<String> onComplete;
  final bool enabled;

  /// Optional button in the bottom-left gap of the pad (e.g. Face ID).
  final Widget? extraKey;

  @override
  State<PinPad> createState() => PinPadState();
}

class PinPadState extends State<PinPad> {
  String _digits = '';

  void clear() => setState(() => _digits = '');

  void _tap(String d) {
    if (!widget.enabled || _digits.length >= LockController.pinLength) return;

    HapticFeedback.selectionClick();
    setState(() => _digits += d);

    if (_digits.length == LockController.pinLength) {
      final pin = _digits;

      // Let the last dot fill in before the parent reacts.
      Future.delayed(const Duration(milliseconds: 80), () {
        if (mounted) widget.onComplete(pin);
      });
    }
  }

  void _back() {
    if (!widget.enabled || _digits.isEmpty) return;

    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    Widget key(String d) => _Key(
      onTap: widget.enabled ? () => _tap(d) : null,
      child: Text(
        d,
        style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w500,
          color: c.text,
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < LockController.pinLength; i++)
              Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < _digits.length ? c.text : Colors.transparent,
                  border: Border.all(color: c.textMuted, width: 1.5),
                ),
              ),
          ],
        ),
        const SizedBox(height: 32),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (final d in row) key(d)],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 84,
              height: 72,
              child: Center(child: widget.extraKey),
            ),
            key('0'),
            _Key(
              onTap: widget.enabled ? _back : null,
              child: Icon(LucideIcons.delete, color: c.textMuted),
            ),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    height: 72,
    child: InkResponse(
      onTap: onTap,
      radius: 34,
      child: Center(child: child),
    ),
  );
}

/// Asks for a new PIN twice. Pops with the PIN, or null if the operator
/// backs out.
class CreatePinScreen extends StatefulWidget {
  const CreatePinScreen({super.key});

  static Future<String?> show(BuildContext context) =>
      Navigator.of(context).push<String>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const CreatePinScreen(),
        ),
      );

  @override
  State<CreatePinScreen> createState() => _CreatePinScreenState();
}

class _CreatePinScreenState extends State<CreatePinScreen> {
  final _pad = GlobalKey<PinPadState>();

  String? _first;
  bool _mismatch = false;

  void _onComplete(String pin) {
    final first = _first;

    if (first == null) {
      setState(() {
        _first = pin;
        _mismatch = false;
      });
      _pad.currentState?.clear();

      return;
    }

    if (first == pin) {
      Navigator.of(context).pop(pin);

      return;
    }

    HapticFeedback.heavyImpact();
    setState(() {
      _first = null;
      _mismatch = true;
    });
    _pad.currentState?.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final confirming = _first != null;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        foregroundColor: c.text,
        shape: const Border(),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(LucideIcons.key_round, size: 40, color: c.textMuted),
                const SizedBox(height: 16),
                Text(
                  confirming ? l.pinConfirm : l.pinCreate,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _mismatch ? l.pinMismatch : l.pinCreateHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: _mismatch ? c.error : c.textMuted,
                  ),
                ),
                const SizedBox(height: 32),
                PinPad(key: _pad, onComplete: _onComplete),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
