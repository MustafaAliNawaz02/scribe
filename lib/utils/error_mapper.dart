import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_exception.dart';
import 'logger.dart';

const String _generic = 'Something went wrong. Please try again.';

/// Maps any thrown error to friendly, user-facing text.
String friendlyError(Object error) {
  if (error is FirebaseAuthException) return _authMessage(error.code);
  if (error is FirebaseException) {
    if (error.code == 'permission-denied') return "You don't have permission to do that.";
    if (error.code == 'unavailable') return 'Service unavailable. Check your connection.';
    return _generic;
  }
  if (error is GoogleSignInException) {
    if (error.code == GoogleSignInExceptionCode.clientConfigurationError) {
      Log.e('ErrorMapper', 'Google Sign-In misconfigured (check SHA-1 in Firebase)');
      return 'Google sign-in is not configured correctly.';
    }
    return 'Google sign-in failed. Please try again.';
  }
  if (error is AppException) return error.message;
  return _generic;
}

/// True when the user simply dismissed the Google account sheet.
bool isUserCancelled(Object error) =>
    error is GoogleSignInException && error.code == GoogleSignInExceptionCode.canceled;

String _authMessage(String code) {
  switch (code) {
    case 'invalid-credential':
    case 'user-not-found':
    case 'wrong-password':
      return 'Incorrect email or password.';
    case 'email-already-in-use':
      return 'An account already exists with this email.';
    case 'account-exists-with-different-credential':
      return 'This email is registered with a different sign-in method.';
    case 'weak-password':
      return 'Password is too weak.';
    case 'invalid-email':
      return 'That email address is not valid.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'too-many-requests':
      return 'Too many attempts. Try again later.';
    case 'network-request-failed':
      return 'No internet connection.';
    case 'requires-recent-login':
      return 'Please sign in again to continue.';
    case 'operation-not-allowed':
      return 'This sign-in method is not enabled.';
    default:
      return _generic;
  }
}
