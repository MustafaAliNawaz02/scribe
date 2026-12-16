import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/app_exception.dart';
import '../../models/enums.dart';
import '../../utils/constants.dart';
import '../../utils/logger.dart';
import '../../utils/validators.dart';
import '../image_service.dart';
import '../local_db/daos/outbox_dao.dart';
import '../storage_service.dart';

/// Profile edits: Firebase Auth is updated directly; the `users/{uid}` doc is
/// updated through the outbox so it also works offline.
class ProfileRepository {
  ProfileRepository({
    required this.uid,
    required this.outbox,
    required this.images,
    required this.files,
    FirebaseAuth? auth,
  }) : _auth = auth ?? FirebaseAuth.instance;

  static const _tag = 'ProfileRepository';
  final String uid;
  final OutboxDao outbox;
  final ImageService images;
  final RemoteFileStore files;
  final FirebaseAuth _auth;

  User get _user {
    final u = _auth.currentUser;
    if (u == null) throw const ValidationException('You are signed out');
    return u;
  }

  /// True when the account has a password (email changes need it).
  bool get hasPassword => _user.providerData.any((p) => p.providerId == 'password');

  Future<void> updateName(String name) async {
    final error = Validators.name(name);
    if (error != null) throw ValidationException(error);
    await _user.updateDisplayName(name.trim());
    await _queueProfile({'displayName': name.trim()});
  }

  /// Compresses, uploads to Supabase and points the profile at the new photo.
  /// Needs a connection (the upload is not queued).
  Future<void> updateAvatar(File source) async {
    final previousStoragePath = storagePathFromUrl(_user.photoURL);
    final docs = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final local = await images.compress(
      source,
      p.join(docs.path, 'users', uid, 'profile', 'avatar_$stamp.jpg'),
      maxEdge: ImageConstants.avatarEdge,
    );
    final storagePath = '$uid/profile/avatar_$stamp.jpg';
    final url = await files.upload(storagePath, local);
    await _user.updatePhotoURL(url);
    await _queueProfile({'photoUrl': url, 'photoStoragePath': storagePath});
    if (previousStoragePath != null) {
      try {
        await files.delete([previousStoragePath]);
      } catch (e) {
        Log.d(_tag, 'Old avatar not deleted: $e');
      }
    }
  }

  /// Supabase public URLs end in `/object/public/<bucket>/<path>`; returns
  /// `<path>` for our bucket, or null for other URLs (e.g. a Google photo).
  static String? storagePathFromUrl(String? url) {
    if (url == null) return null;
    final marker = '/object/public/${ImageConstants.bucket}/';
    final i = url.indexOf(marker);
    if (i < 0) return null;
    return Uri.decodeComponent(url.substring(i + marker.length).split('?').first);
  }

  /// Sends a verification link to [newEmail]; the email changes once the user
  /// confirms it. Re-authenticates with [password] first.
  Future<void> changeEmail(String newEmail, String password) async {
    final error = Validators.email(newEmail);
    if (error != null) throw ValidationException(error);
    final user = _user;
    final current = user.email;
    if (current == null) throw const ValidationException('This account has no email');
    await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: current, password: password));
    await user.verifyBeforeUpdateEmail(newEmail.trim());
  }

  /// The doc write is merged, so only the given fields change. The current
  /// name/email are always included so a coalesced outbox row stays complete.
  Future<void> _queueProfile(Map<String, Object?> fields) => outbox.enqueue(
        EntityType.profile,
        uid,
        OutboxOp.upsert,
        extra: jsonEncode({
          'displayName': _user.displayName,
          'email': _user.email,
          'photoUrl': _user.photoURL,
          ...fields,
        }),
      );
}
