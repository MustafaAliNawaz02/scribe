import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../utils/constants.dart';
import '../utils/error_mapper.dart';
import '../utils/logger.dart';
import 'settings_service.dart';

/// Email/password and Google authentication on top of Firebase Auth.
class AuthService {
  AuthService(this._settings, {FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  static const _tag = 'AuthService';
  final SettingsService _settings;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  bool _googleReady = false;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Also fires on profile changes (name, photo, email).
  Stream<User?> get userChanges => _auth.userChanges();

  Future<void> register(String name, String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    await cred.user!.updateDisplayName(name.trim());
    await _createUserDoc(cred.user!, name.trim());
    await _settings.setRememberMe(true);
  }

  Future<void> signIn(String email, String password, {required bool rememberMe}) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    await _settings.setRememberMe(rememberMe);
    await _settings.setRememberedEmail(rememberMe ? email.trim() : '');
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Returns false when the user dismissed the Google account sheet.
  Future<bool> signInWithGoogle({bool rememberMe = true}) async {
    try {
      final google = GoogleSignIn.instance;
      if (!_googleReady) {
        await google.initialize(serverClientId: AuthConstants.googleServerClientId);
        _googleReady = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      final cred = await _auth
          .signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      final user = cred.user!;
      if (cred.additionalUserInfo?.isNewUser ?? false) {
        await _createUserDoc(user, user.displayName ?? '');
      }
      await _settings.setRememberMe(rememberMe);
      return true;
    } catch (e) {
      if (isUserCancelled(e)) return false;
      Log.e(_tag, 'Google sign-in failed', e);
      rethrow;
    }
  }

  Future<void> signOut() async {
    if (_googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (e) {
        Log.e(_tag, 'Google sign-out failed', e);
      }
    }
    await _auth.signOut();
  }

  /// True when the account signs in with Google (no password to ask for).
  bool get usesGoogle =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'google.com') ?? false;

  /// Firebase requires a recent sign-in before deleting an account.
  /// Returns false if the user dismissed the Google sheet.
  Future<bool> reauthenticate({String? password}) async {
    final user = _auth.currentUser!;
    if (usesGoogle) {
      try {
        final google = GoogleSignIn.instance;
        if (!_googleReady) {
          await google.initialize(serverClientId: AuthConstants.googleServerClientId);
          _googleReady = true;
        }
        final account = await google.authenticate();
        await user.reauthenticateWithCredential(
            GoogleAuthProvider.credential(idToken: account.authentication.idToken));
      } catch (e) {
        if (isUserCancelled(e)) return false;
        rethrow;
      }
    } else {
      await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: user.email!, password: password ?? ''));
    }
    return true;
  }

  /// Deletes the Firebase user (data must be removed first), then signs out of Google.
  Future<void> deleteCurrentUser() async {
    await _auth.currentUser!.delete();
    await _settings.setRememberedEmail('');
    if (_googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (e) {
        Log.e(_tag, 'Google sign-out failed', e);
      }
    }
  }

  Future<void> _createUserDoc(User user, String name) =>
      _db.collection(AuthConstants.usersCollection).doc(user.uid).set({
        'displayName': name,
        'email': user.email,
        'photoUrl': user.photoURL,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
}
