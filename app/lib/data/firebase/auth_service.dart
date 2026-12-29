import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/app_router.dart';

/// Maps a verified Firebase Auth custom claim string onto [UserRole].
/// Returns `null` for missing or unrecognised role strings (never defaults to admin).
UserRole? parseRoleClaim(Object? rawRole) {
  return switch (rawRole) {
    'customer' => UserRole.customer,
    'retailer' => UserRole.retailer,
    'manufacturer' => UserRole.manufacturer,
    'admin' => UserRole.admin,
    _ => null,
  };
}

class AuthSession {
  const AuthSession({
    required this.uid,
    required this.role,
    required this.idToken,
    this.businessId,
    this.email,
  });

  final String uid;
  final UserRole role;
  final String idToken;
  final String? businessId;
  final String? email;
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Thin wrapper over Firebase Auth enforcing server-issued custom role claims.
class TrustTagAuthService {
  TrustTagAuthService({FirebaseAuth? auth}) : _authOverride = auth;

  final FirebaseAuth? _authOverride;

  bool get isFirebaseReady => _authOverride != null || Firebase.apps.isNotEmpty;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  /// Signs in a business or admin user with email + password and reads their
  /// authoritative `role` custom claim from the refreshed ID token.
  Future<AuthSession> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Sign-in did not return a user account.');
      }

      // Force token refresh so newly granted custom claims are picked up immediately.
      final tokenResult = await user.getIdTokenResult(true);
      final claims = tokenResult.claims ?? const <String, dynamic>{};
      final role = parseRoleClaim(claims['role']);
      if (role == null) {
        await _auth.signOut();
        throw const AuthFailure(
          'This account has no assigned role yet. Ask an admin to verify it.',
        );
      }

      final rawBusinessId = claims['businessId'];
      return AuthSession(
        uid: user.uid,
        role: role,
        idToken: tokenResult.token ?? '',
        businessId: rawBusinessId is String ? rawBusinessId : null,
        email: user.email,
      );
    } on FirebaseAuthException catch (err) {
      throw AuthFailure(_friendlyAuthMessage(err.code));
    }
  }

  /// Returns a fresh Firebase ID token for `Authorization: Bearer <token>` API calls.
  Future<String?> getFreshIdToken() async {
    if (!isFirebaseReady) return null;
    final user = _auth.currentUser;
    if (user == null) return null;
    return user.getIdToken(false);
  }

  Future<void> signOut() async {
    if (!isFirebaseReady) return;
    await _auth.signOut();
  }

  String _friendlyAuthMessage(String code) {
    return switch (code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Incorrect email or password.',
      'invalid-email' => 'Enter a valid email address.',
      'too-many-requests' => 'Too many attempts. Please wait a moment and try again.',
      'user-disabled' => 'This account has been disabled.',
      'network-request-failed' => 'Network error. Check your internet connection.',
      _ => 'Sign-in failed ($code). Please try again.',
    };
  }
}

final trustTagAuthServiceProvider = Provider<TrustTagAuthService>(
  (ref) => TrustTagAuthService(),
);

class ActiveAuthSessionNotifier extends Notifier<AuthSession?> {
  @override
  AuthSession? build() => null;

  void setSession(AuthSession? session) {
    state = session;
  }
}

final activeAuthSessionProvider =
    NotifierProvider<ActiveAuthSessionNotifier, AuthSession?>(
  ActiveAuthSessionNotifier.new,
);
