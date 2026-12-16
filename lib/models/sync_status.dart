/// What the SyncBadge shows.
sealed class SyncStatus {
  const SyncStatus();
}

class SyncedStatus extends SyncStatus {
  const SyncedStatus();
}

class SyncingStatus extends SyncStatus {
  const SyncingStatus();
}

class PendingStatus extends SyncStatus {
  const PendingStatus(this.count);
  final int count;
}

class OfflineStatus extends SyncStatus {
  const OfflineStatus();
}

class ErrorStatus extends SyncStatus {
  const ErrorStatus(this.count);
  final int count;
}
