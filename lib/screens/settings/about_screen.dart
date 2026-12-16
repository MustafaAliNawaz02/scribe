import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/shell_providers.dart';
import '../../utils/constants.dart';
import '../../widgets/dialogs.dart';

final packageInfoProvider = FutureProvider((ref) => PackageInfo.fromPlatform());

class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  // Tap the version 7 times to show developer tools (as on Android).
  int _taps = 0;
  bool get _devMode => _taps >= 7;

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(packageInfoProvider).value;
    final theme = Theme.of(context);
    final version = info == null ? '' : '${info.version} (${info.buildNumber})';
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(padding: const EdgeInsets.all(UiConstants.pagePadding), children: [
        Icon(Icons.graphic_eq, size: 64, color: theme.colorScheme.primary),
        const SizedBox(height: LayoutConstants.gap),
        Text(AppConstants.appName, textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
        GestureDetector(
          onTap: () => setState(() => _taps++),
          child: Text('Version $version', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ),
        const SizedBox(height: UiConstants.fieldGap),
        const Text(LegalText.about, textAlign: TextAlign.center),
        const SizedBox(height: UiConstants.fieldGap),
        Text(LegalText.credits, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        const SizedBox(height: UiConstants.fieldGap),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: const Text('Get a free Groq API key'),
          trailing: const Icon(Icons.open_in_new),
          onTap: () => launchUrl(Uri.parse('https://console.groq.com/keys'), mode: LaunchMode.externalApplication),
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.privacy),
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Open-source licences'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showLicensePage(
            context: context,
            applicationName: AppConstants.appName,
            applicationVersion: version,
          ),
        ),
        if (_devMode) ...[
          const Divider(),
          Text('Developer', style: theme.textTheme.titleSmall),
          ListTile(
            leading: const Icon(Icons.storage),
            title: const Text('Local data'),
            onTap: () => context.push(Routes.data),
          ),
          ListTile(
            leading: const Icon(Icons.science_outlined),
            title: const Text('Pipeline spike'),
            onTap: () => context.push(Routes.spike),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Copy push token'),
            subtitle: const Text('Paste it in Firebase Console > Messaging > Send test message'),
            onTap: () async {
              final token = ref.read(messagingServiceProvider).token;
              if (token == null) {
                showSnack(context, 'No token yet');
                return;
              }
              await Clipboard.setData(ClipboardData(text: token));
              if (context.mounted) showSnack(context, 'Token copied');
            },
          ),
        ],
      ]),
    );
  }
}
