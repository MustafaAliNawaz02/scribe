import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/messaging_service.dart';
import '../services/share_intake_service.dart';
import '../services/widget_sync_service.dart';
import 'db_providers.dart';

/// Recreated per user (watches the uid) and stopped on logout.
final messagingServiceProvider = Provider<MessagingService>((ref) {
  ref.watch(currentUidProvider);
  final service = MessagingService();
  ref.onDispose(service.stop);
  return service;
});

final shareIntakeProvider = Provider<ShareIntakeService>((ref) {
  ref.watch(currentUidProvider);
  final service = ShareIntakeService();
  ref.onDispose(service.stop);
  return service;
});

final widgetSyncProvider = Provider<WidgetSyncService>((ref) => WidgetSyncService());
