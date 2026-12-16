import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/auth_providers.dart';
import '../../providers/db_providers.dart';
import '../../providers/job_providers.dart';
import '../../providers/shell_providers.dart';
import '../../providers/sync_providers.dart';
import '../../utils/constants.dart';
import '../../utils/logger.dart';

/// Bottom navigation (phones) / navigation rail (wide or landscape) around the
/// four main tabs. Also starts the signed-in services: job worker, sync,
/// push messages, notification taps and share-sheet intake.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  static const _tag = 'HomeShell';
  static const _destinations = [
    (icon: Icons.home_outlined, selected: Icons.home, label: 'Home'),
    (icon: Icons.library_books_outlined, selected: Icons.library_books, label: 'Library'),
    (icon: Icons.mic_none, selected: Icons.mic, label: 'Record'),
    (icon: Icons.settings_outlined, selected: Icons.settings, label: 'Settings'),
  ];

  StreamSubscription<String>? _widgetTaps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
    // Mirror the library onto the home-screen widget.
    ref.listenManual(transcriptsStreamProvider, (_, next) {
      final list = next.value;
      if (list != null) ref.read(widgetSyncProvider).push(list);
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _widgetTaps?.cancel();
    super.dispose();
  }

  /// Home-screen widget tap: tabs switch branch, everything else opens on top.
  void _openWidgetRoute(String route) {
    if (!mounted) return;
    const tabs = {Routes.home, Routes.library, Routes.record, Routes.settings};
    tabs.contains(route) ? context.go(route) : context.push(route);
  }

  Future<void> _bootstrap() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final notifications = ref.read(notificationServiceProvider);
    notifications.onTap = _openPayload;
    final launch = await notifications.launchPayload();
    if (launch != null) _openPayload(launch);

    final widgetSync = ref.read(widgetSyncProvider);
    _widgetTaps = widgetSync.taps.listen(_openWidgetRoute);
    final fromWidget = await widgetSync.initialRoute();
    if (fromWidget != null) _openWidgetRoute(fromWidget);

    await ref.read(shareIntakeProvider).start((path) {
      if (mounted) context.push(Routes.newWithFile(path, 'shared'));
    });
    await ref.read(messagingServiceProvider).start(
          uid: uid,
          enabled: ref.read(settingsServiceProvider).notificationsEnabled,
          local: notifications,
          onRoute: (route) {
            if (mounted) context.push(route);
          },
        );
  }

  void _openPayload(String payload) {
    if (!mounted) return;
    if (payload.startsWith(JobConstants.payloadTranscriptPrefix)) {
      context.push(Routes.transcript(payload.substring(JobConstants.payloadTranscriptPrefix.length)));
    } else if (payload.startsWith('/')) {
      context.push(payload);
    } else {
      Log.d(_tag, 'Ignoring notification payload $payload');
    }
  }

  void _select(int index) =>
      widget.shell.goBranch(index, initialLocation: index == widget.shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    // Keeps the worker and sync alive for this user (side effect of watching).
    ref.watch(jobServiceProvider);
    ref.watch(syncServiceProvider);

    final shell = widget.shell;
    final size = MediaQuery.sizeOf(context);
    final useRail = size.width >= LayoutConstants.compactMaxWidth;

    final body = PopScope(
      // Back on another tab goes Home first, then exits.
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: shell,
    );

    if (useRail) {
      return Scaffold(
        body: SafeArea(
          child: Row(children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                      icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: Text(d.label)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ]),
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _select,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: d.label),
        ],
      ),
    );
  }
}
