import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Memanggil [onSignedOut] ketika sesi yang tadinya aktif berakhir: logout,
/// token dicabut server, atau akun dihapus.
StreamSubscription<AuthState> listenForSignOut(
  Stream<AuthState> states,
  VoidCallback onSignedOut,
) {
  var signedIn = false;

  return states.listen(
    (state) {
      if (state.session != null) {
        signedIn = true;
      } else if (signedIn && state.event == AuthChangeEvent.signedOut) {
        signedIn = false;
        onSignedOut();
      }
    },
    // Misalnya refresh token gagal karena jaringan; sesi tetap dipertahankan.
    onError: (Object error) {
      debugPrint('Status autentikasi: ${error.runtimeType}');
    },
  );
}
