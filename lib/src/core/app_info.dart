import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Which build this is, read from the bundle rather than from a constant
/// somebody has to remember to bump.
///
/// It was a `const kAppVersion = '1.0.0'` with a comment asking the next
/// person to keep it in step with pubspec.yaml. Nobody keeps those in step,
/// and the one place it is used — the support handoff — is exactly where a
/// wrong answer wastes a support reply.
class AppInfo {
  const AppInfo({required this.version, required this.build});

  /// `1.0.0`.
  final String version;

  /// The build number after the `+` in pubspec — `1`.
  final String build;

  /// What a person reads: `1.0.0 (1)`.
  String get display => '$version ($build)';

  /// What support needs pasted into a ticket.
  String get diagnostics =>
      'Komero $display · ${Platform.operatingSystem} '
      '${Platform.operatingSystemVersion}';

  static const unknown = AppInfo(version: '—', build: '—');
}

/// Resolved once at startup. Reading the bundle is a platform channel call,
/// so screens watch this rather than awaiting it themselves.
final appInfoProvider = FutureProvider<AppInfo>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();

    return AppInfo(version: info.version, build: info.buildNumber);
  } catch (_) {
    // A widget test, or a platform with no bundle to read.
    return AppInfo.unknown;
  }
});
