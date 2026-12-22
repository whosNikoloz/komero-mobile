import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dashboard/dashboard_screen.dart' show meProvider;

/// Asking what the signed-in operator may do. For showing and hiding only: the
/// backend checks every call. False until the session is known.
extension Access on WidgetRef {
  /// Rebuilds the widget when the answer changes. Use in `build`.
  bool allowed(String key) => watch(meProvider).value?.can(key) ?? false;

  /// The answer right now, for callbacks.
  bool allowedNow(String key) => read(meProvider).value?.can(key) ?? false;
}
