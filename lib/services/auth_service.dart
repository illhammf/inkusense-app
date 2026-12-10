import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import 'auth_error_message.dart';
import 'supabase_service.dart';

class AuthService {
  final SupabaseService _supabase = SupabaseService();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: AppConstants.googleWebClientId.isEmpty
        ? null
        : AppConstants.googleWebClientId,
  );

  // Email/Password Login
  Future<AuthResponse> signInWithEmail(String email, String password) async {
    return await _supabase.client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  // Email/Password Register
  Future<AuthResponse> signUpWithEmail(String email, String password, String fullName) async {
    return await _supabase.client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName}, // Data will be handled by the SQL trigger
    );
  }

  // Google Sign-In
  Future<AuthResponse?> signInWithGoogle() async {
    if (AppConstants.googleWebClientId.isEmpty) {
      throw const GoogleSignInNotConfigured();
    }

    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final accessToken = googleAuth.accessToken;
    final idToken = googleAuth.idToken;

    if (accessToken == null || idToken == null) {
      throw 'No Access Token found.';
    }

    return await _supabase.client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  // Guest Sign-In
  Future<AuthResponse> signInAnonymously() async {
    return await _supabase.client.auth.signInAnonymously();
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _supabase.client.auth.signOut();
    } on AuthException {
      // SDK menghapus sesi lokal sebelum memberi tahu server. Bila hanya
      // panggilan server yang gagal, pengguna sudah keluar di perangkat ini.
      if (_supabase.currentUser != null) rethrow;
    }

    // Google dibersihkan belakangan agar kegagalannya tidak menahan logout.
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Google sign-out dilewati (${e.runtimeType}).');
    }
  }
}
