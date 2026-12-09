import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../constants/app_constants.dart';
import 'supabase_service.dart';

class AuthService {
  final SupabaseService _supabase = SupabaseService();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: AppConstants.googleWebClientId,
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
    try {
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
    } catch (e) {
      throw Exception('Google Sign In failed: $e');
    }
  }

  // Guest Sign-In
  Future<AuthResponse> signInAnonymously() async {
    try {
      return await _supabase.client.auth.signInAnonymously();
    } catch (e) {
      throw Exception('Guest Sign In failed: $e');
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _supabase.client.auth.signOut();
  }
}
