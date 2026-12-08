package ge.komero.komero_mobile

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity, not FlutterActivity: the biometric prompt behind
// the app lock (local_auth) is a FragmentActivity-hosted dialog, and on a
// plain FlutterActivity it throws at the moment it is shown — which is the
// moment the operator is locked out of their own app.
class MainActivity : FlutterFragmentActivity()
