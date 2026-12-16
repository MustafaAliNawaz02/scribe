import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'providers/settings_provider.dart';
import 'router.dart';
import 'utils/constants.dart';

class ScribeApp extends ConsumerStatefulWidget {
  const ScribeApp({super.key});

  @override
  ConsumerState<ScribeApp> createState() => _ScribeAppState();
}

class _ScribeAppState extends ConsumerState<ScribeApp> {
  late final GoRouter _router = buildRouter();

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp.router(
      title: AppConstants.appName,
      routerConfig: _router,
      themeMode: settings.themeMode,
      theme: ThemeData(colorSchemeSeed: UiConstants.seedColor),
      darkTheme: ThemeData(
          colorSchemeSeed: UiConstants.seedColor, brightness: Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(settings.fontScale)),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
