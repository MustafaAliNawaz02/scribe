import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../utils/constants.dart';
import '../utils/logger.dart';
import 'notification_service.dart';

/// Uses the FCM token API (deprecated in firebase_messaging 17 in favour of
/// FID registration, which needs a manifest flag and disables tokens). Tokens
/// are what Firebase Console's "Send test message" expects, so we keep them.
///
/// Firebase Cloud Messaging: stores this device's token on `users/{uid}`,
/// shows foreground messages as local notifications and routes taps.
///
/// Demo: Firebase Console > Messaging > "Send test message" to the token shown
/// in About (debug section). Add a data field `route` (e.g. `/stats`) to deep-link.
class MessagingService {
  MessagingService({FirebaseMessaging? messaging, FirebaseFirestore? firestore})
      : _messaging = messaging ?? FirebaseMessaging.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  static const _tag = 'MessagingService';
  static const _tokensField = 'fcmTokens';
  final FirebaseMessaging _messaging;
  final FirebaseFirestore _db;
  final _subs = <StreamSubscription<dynamic>>[];
  String? _uid;
  String? token;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection(AuthConstants.usersCollection).doc(uid);

  /// Registers the token (if [enabled]) and wires listeners. [onRoute] gets
  /// the `route` data field of a tapped message.
  Future<void> start({
    required String uid,
    required bool enabled,
    required NotificationService local,
    required void Function(String route) onRoute,
  }) async {
    _uid = uid;
    try {
      await _messaging.requestPermission();
      if (enabled) await _saveToken();
      // ignore: deprecated_member_use
      _subs.add(_messaging.onTokenRefresh.listen((t) {
        token = t;
        if (enabled) unawaited(_addToken(t));
      }));
      _subs.add(FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n == null || !enabled) return;
        unawaited(local.showRemote(n.title ?? AppConstants.appName, n.body ?? '', m.data['route'] as String?));
      }));
      _subs.add(FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m, onRoute)));
      final initial = await _messaging.getInitialMessage();
      if (initial != null) _open(initial, onRoute);
    } catch (e, st) {
      Log.e(_tag, 'FCM setup failed', e, st);
    }
  }

  void _open(RemoteMessage m, void Function(String route) onRoute) {
    final route = m.data['route'];
    if (route is String && route.startsWith('/')) onRoute(route);
  }

  /// Settings toggle: adds or removes this device's token.
  Future<void> setEnabled(bool enabled) async {
    try {
      if (enabled) {
        await _saveToken();
      } else {
        // ignore: deprecated_member_use
        final t = token ?? await _messaging.getToken();
        if (t != null && _uid != null) {
          await _userDoc(_uid!).set({
            _tokensField: FieldValue.arrayRemove([t]),
          }, SetOptions(merge: true));
        }
      }
    } catch (e, st) {
      Log.e(_tag, 'Could not update token', e, st);
    }
  }

  Future<void> _saveToken() async {
    // ignore: deprecated_member_use
    final t = await _messaging.getToken();
    token = t;
    if (t != null) await _addToken(t);
  }

  Future<void> _addToken(String t) async {
    final uid = _uid;
    if (uid == null) return;
    await _userDoc(uid).set({
      _tokensField: FieldValue.arrayUnion([t]),
    }, SetOptions(merge: true));
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _uid = null;
  }
}
