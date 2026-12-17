import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/admin_access.dart';
import '../models/customer_profile.dart';
import 'customer_repository.dart';

class AuthService {
  AuthService({FirebaseAuth? auth, CustomerRepository? customers})
    : _auth = auth ?? FirebaseAuth.instance,
      _customers = customers ?? CustomerRepository();

  static Future<void>? _googleSignInInitialization;

  Future<void> _ensureGoogleSignInInitialized() {
    final existing = _googleSignInInitialization;
    if (existing != null) return existing;
    final future = GoogleSignIn.instance.initialize().catchError((
      Object error,
    ) {
      _googleSignInInitialization = null;
      throw error;
    });
    _googleSignInInitialization = future;
    return future;
  }

  final FirebaseAuth _auth;
  final CustomerRepository _customers;

  Stream<User?> authChanges() => _auth.authStateChanges();

  Future<void> signIn({required String email, required String password}) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (!isAdminUser(result.user)) {
      await _customers.ensureProfile(result.user!);
    }
  }

  Future<void> signInWithGoogle() async {
    await _ensureGoogleSignInInitialized();
    final googleUser = await GoogleSignIn.instance.authenticate();
    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-credential',
        message: 'Google sign-in did not return an ID token.',
      );
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final result = await _auth.signInWithCredential(credential);
    if (!isAdminUser(result.user)) {
      await _customers.ensureProfile(result.user!);
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    if (email.trim().toLowerCase() == adminEmail) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await result.user!.updateDisplayName(name.trim());
    // The admin account is authenticated through the same auth flow, but it
    // must never be written into the customer collection.  Otherwise the
    // admin can reappear in Customer Management after registering or
    // reinstalling the app.
    if (!isAdminUser(result.user)) {
      await _customers.ensureProfile(
        result.user!,
        name: name.trim(),
        phoneNumber: phoneNumber.trim(),
      );
    }
  }

  Future<void> updateProfile(CustomerProfile profile) async {
    final name = profile.name;
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Name cannot be empty.');
    }
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Sign in before editing your profile.',
      );
    }
    if (isAdminUser(user)) throw StateError('Customer account required');
    if (user.displayName != cleanName) await user.updateDisplayName(cleanName);
    await _customers.saveProfile(await _customers.codeForUid(user.uid), profile);
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() async {
    try {
      await _ensureGoogleSignInInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Local Google session cleanup is best-effort; still sign out of Firebase.
    }
    await _auth.signOut();
  }
}
