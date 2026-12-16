import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Online/offline state. "Online" means any non-`none` network.
class ConnectivityService {
  ConnectivityService([Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();
  final Connectivity _connectivity;

  static bool _isOnline(List<ConnectivityResult> r) =>
      r.any((c) => c != ConnectivityResult.none);

  Future<bool> get isOnline async => _isOnline(await _connectivity.checkConnectivity());

  Stream<bool> get onlineChanges =>
      _connectivity.onConnectivityChanged.map(_isOnline).distinct();

  /// Completes when the device is online (immediately if it already is).
  Future<void> waitUntilOnline() async {
    if (await isOnline) return;
    await onlineChanges.firstWhere((online) => online);
  }
}
