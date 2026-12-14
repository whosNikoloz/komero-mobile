import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Face ID / fingerprint / device PIN in front of the app.
///
/// The case for it: this app shows the day's takings and can send a card
/// payment back out of the till (`api/admin/orders/{id}/refund`), the operator
/// token is good for about a year with no refresh, and the phone it runs on
/// gets handed across a counter all day. Everything else in the app is
/// guarded by a token nobody has to re-enter — which is the right trade for
/// speed, and the wrong one for an unattended phone.
///
/// Deliberately the device's own authentication rather than a Komero PIN: the
/// biometric never leaves the secure enclave, there is no new secret to store
/// or reset, and the fallback is the lock screen the operator already knows.
///
/// Turning it on always sets a 4-digit app PIN too: the lock screen asks for
/// Face ID first and takes the PIN when Face ID does not work. Only a salted
/// hash of it is kept, in the keychain.
class LockController extends Notifier<LockState> {
  static const _kEnabled = 'komero_app_lock';
  static const _kPinHash = 'komero_app_lock_pin_hash';
  static const _kPinSalt = 'komero_app_lock_pin_salt';

  static const pinLength = 4;

  /// Wrong PINs allowed before a pause, and how long the pause is.
  static const _maxAttempts = 5;
  static const _lockout = Duration(seconds: 30);

  final _secure = const FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  int _failedAttempts = 0;

  /// How long the app may sit in the background before it asks again. Short
  /// enough that a pocketed phone is covered; long enough that answering a
  /// call, photographing a product or picking an image out of the gallery
  /// does not cost a face scan each time.
  static const _grace = Duration(seconds: 45);

  final _auth = LocalAuthentication();

  DateTime? _leftAt;

  @override
  LockState build() {
    Future.microtask(_restore);

    return const LockState();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_kEnabled) ?? false;
      final hasPin = await _readPinHash() != null;

      state = LockState(
        enabled: enabled,
        hasPin: hasPin,
        // Enabled means locked on a cold start, always: the whole point is
        // that opening the app from the tray asks.
        locked: enabled,
        restored: true,
      );
    } catch (_) {
      state = const LockState(restored: true);
    }
  }

  /// Whether this device can do it at all. A phone with no biometric and no
  /// screen lock cannot, and offering the switch there would be a setting
  /// that silently does nothing.
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Turns the lock on with [pin] as the fallback. A PIN is always set, so
  /// the operator is never left with only a Face ID that does not work.
  Future<void> enableWithPin(String pin) async {
    await _writePin(pin);

    state = state.copyWith(hasPin: true);

    await _persistEnabled(true);
  }

  /// Turns the lock off and forgets the app PIN, if there was one.
  Future<void> disable() async {
    await _clearPin();

    state = state.copyWith(hasPin: false);

    await _persistEnabled(false);
  }

  Future<void> _persistEnabled(bool enabled) async {
    state = state.copyWith(enabled: enabled, locked: false);

    try {
      (await SharedPreferences.getInstance()).setBool(_kEnabled, enabled);
    } catch (_) {
      // The setting does not survive a restart; the lock still works now.
    }
  }

  /// When the PIN pad is paused after too many wrong tries, until when.
  DateTime? get pinLockedUntil => _pinLockedUntil;
  DateTime? _pinLockedUntil;

  /// Checks [pin] and unlocks on a match. Every [_maxAttempts] wrong tries
  /// pause the pad for [_lockout], so four digits cannot simply be walked.
  Future<bool> unlockWithPin(String pin) async {
    final until = _pinLockedUntil;

    if (until != null && DateTime.now().isBefore(until)) return false;

    final ok = await verifyPin(pin);

    if (ok) {
      _failedAttempts = 0;
      _pinLockedUntil = null;
      state = state.copyWith(locked: false);

      return true;
    }

    _failedAttempts++;

    if (_failedAttempts % _maxAttempts == 0) {
      _pinLockedUntil = DateTime.now().add(_lockout);
    }

    return false;
  }

  Future<bool> verifyPin(String pin) async {
    try {
      final hash = await _readPinHash();
      final salt = await _secure.read(key: _kPinSalt);

      if (hash == null || salt == null) return false;

      return _hash(pin, salt) == hash;
    } catch (e) {
      debugPrint('[lock] reading the PIN failed: $e');

      return false;
    }
  }

  Future<String?> _readPinHash() async {
    try {
      return await _secure.read(key: _kPinHash);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writePin(String pin) async {
    final rnd = Random.secure();
    final salt = base64Url.encode(List.generate(16, (_) => rnd.nextInt(256)));

    await _secure.write(key: _kPinSalt, value: salt);
    await _secure.write(key: _kPinHash, value: _hash(pin, salt));
  }

  Future<void> _clearPin() async {
    try {
      await _secure.delete(key: _kPinHash);
      await _secure.delete(key: _kPinSalt);
    } catch (_) {}
  }

  static String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  /// Prompts, and unlocks on success. Returns false when the operator backs
  /// out or the device refuses — the gate stays up and offers to try again,
  /// rather than falling open.
  Future<bool> authenticate() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Komero',
        options: const AuthenticationOptions(
          stickyAuth: true,
          // The device passcode is the fallback: a wet or gloved hand in a
          // stockroom fails a fingerprint all day, and locking the operator
          // out of their own till is worse than a typed PIN.
          biometricOnly: false,
        ),
      );

      if (ok) state = state.copyWith(locked: false);

      return ok;
    } catch (e) {
      debugPrint('[lock] authentication failed: $e');

      return false;
    }
  }

  /// Called by the lifecycle watcher. Backgrounding starts the clock;
  /// returning after [_grace] locks.
  void onBackgrounded() {
    if (!state.enabled) return;

    _leftAt = DateTime.now();
  }

  void onResumed() {
    if (!state.enabled || state.locked) return;

    final left = _leftAt;

    if (left == null) return;

    if (DateTime.now().difference(left) >= _grace) {
      state = state.copyWith(locked: true);
    }

    _leftAt = null;
  }
}

@immutable
class LockState {
  const LockState({
    this.enabled = false,
    this.locked = false,
    this.restored = false,
    this.hasPin = false,
  });

  final bool enabled;
  final bool locked;

  /// An app PIN was set as the fallback for Face ID.
  final bool hasPin;

  /// False until the preference has been read, so the gate does not flash
  /// past on a cold start before it knows it should be up.
  final bool restored;

  LockState copyWith({
    bool? enabled,
    bool? locked,
    bool? restored,
    bool? hasPin,
  }) =>
      LockState(
        enabled: enabled ?? this.enabled,
        locked: locked ?? this.locked,
        restored: restored ?? this.restored,
        hasPin: hasPin ?? this.hasPin,
      );
}

final lockProvider = NotifierProvider<LockController, LockState>(
  LockController.new,
);
