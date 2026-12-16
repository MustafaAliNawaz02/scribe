import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../providers/auth_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/shell_providers.dart';
import '../../providers/transcript_providers.dart';
import '../../utils/app_theme.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../utils/validators.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/sync_badge.dart';

/// All preferences, grouped. Every change is saved immediately.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _keyMessage;

  /// Saves a pref then rebuilds this screen.
  Future<void> _set(Future<void> Function() write) async {
    await write();
    if (mounted) setState(() {});
  }

  Future<void> _editKey() async {
    final key = await textInputDialog(context,
        title: 'Your Groq API key',
        label: 'gsk_…',
        helper: 'Free at console.groq.com. Leave the built-in key if it works for you.',
        obscure: true,
        validator: Validators.groqKey);
    if (key == null) return;
    await _set(() => ref.read(settingsServiceProvider).setGroqKeyOverride(key));
    await _testKey();
  }

  Future<void> _testKey() async {
    setState(() => _keyMessage = 'Testing…');
    try {
      final models = await ref.read(groqServiceProvider).listModels();
      final ok = models.any((m) => m.id == GroqConstants.whisperModel);
      if (mounted) setState(() => _keyMessage = ok ? 'Key works' : 'Key works, but Whisper is not available');
    } catch (e) {
      if (mounted) setState(() => _keyMessage = friendlyError(e));
    }
  }

  Future<void> _editVocab() async {
    final s = ref.read(settingsServiceProvider);
    final text = await textInputDialog(context,
        title: 'Default vocabulary hints',
        initial: s.defaultVocabHint,
        helper: 'Names and terms Whisper should spell correctly, e.g. "Dr. Qureshi, eigenvalue, LUMS".',
        maxLines: 4,
        maxLength: DataConstants.vocabularyHintMax);
    if (text != null) await _set(() => s.setDefaultVocabHint(text));
  }

  Future<void> _signOut() async {
    final ok = await confirmDialog(context,
        title: 'Sign out?',
        message: 'Transcriptions in progress pause and continue when you sign in again.',
        confirmLabel: 'Sign out',
        destructive: false);
    if (!ok) return;
    try {
      await ref.read(widgetSyncProvider).clear();
      await ref.read(authServiceProvider).signOut();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _deleteAccount() async {
    final ok = await confirmDialog(context,
        title: 'Delete account?',
        message: 'This permanently deletes your account, all transcripts, folders, presets and photos, '
            'on this phone and in the cloud. It cannot be undone.',
        confirmLabel: 'Delete everything');
    if (!ok || !mounted) return;
    final auth = ref.read(authServiceProvider);
    String? password;
    if (!auth.usesGoogle) {
      password = await textInputDialog(context,
          title: 'Confirm your password',
          label: 'Password',
          obscure: true,
          confirmLabel: 'Delete account',
          validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null);
      if (password == null || !mounted) return;
    }
    final account = ref.read(accountServiceProvider);
    final widgetSync = ref.read(widgetSyncProvider);
    final messenger = ScaffoldMessenger.of(context);
    // The router may drop the dialog itself once the user is signed out,
    // so close it only while it's still showing.
    BuildContext? dialog;
    void closeDialog() {
      final c = dialog;
      if (c != null && c.mounted) Navigator.of(c).pop();
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) {
        dialog = c;
        return const AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: UiConstants.fieldGap),
          Expanded(child: Text('Deleting your account…')),
        ]),
        );
      },
    );
    try {
      if (!await auth.reauthenticate(password: password)) {
        closeDialog();
        return;
      }
      await widgetSync.clear();
      await account.deleteAccount();
      closeDialog();
      messenger.showSnackBar(const SnackBar(content: Text('Your account was deleted')));
    } catch (e) {
      closeDialog();
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(UiConstants.fieldGap, UiConstants.fieldGap, UiConstants.fieldGap, 0),
        child: Text(text,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsServiceProvider);
    final app = ref.watch(settingsProvider);
    final user = ref.watch(userProfileProvider).value;
    final maxChars = s.sendToAiMaxChars;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), actions: const [SyncBadge()]),
      body: ListView(padding: const EdgeInsets.only(bottom: UiConstants.pagePadding), children: [
        // ------------------------------------------------------------ account
        ListTile(
          leading: CircleAvatar(
            backgroundImage: user?.photoURL == null ? null : NetworkImage(user!.photoURL!),
            child: user?.photoURL == null ? const Icon(Icons.person) : null,
          ),
          title: Text((user?.displayName ?? '').isEmpty ? 'Your profile' : user!.displayName!),
          subtitle: Text(user?.email ?? ''),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.profile),
        ),

        _header('Appearance'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: UiConstants.fieldGap, vertical: LayoutConstants.gap),
          child: SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
              ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
            ],
            selected: {app.themeMode},
            onSelectionChanged: (v) => ref.read(settingsProvider.notifier).setThemeMode(v.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(UiConstants.fieldGap, LayoutConstants.gap, UiConstants.fieldGap, 0),
          child: Text('Colour theme', style: Theme.of(context).textTheme.bodyLarge),
        ),
        SizedBox(
          height: 84,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: UiConstants.fieldGap, vertical: LayoutConstants.gap),
            children: [
              for (final p in AppPalette.values)
                Padding(
                  padding: const EdgeInsets.only(right: UiConstants.fieldGap),
                  child: _PaletteSwatch(
                    palette: p,
                    selected: app.palette == p,
                    onTap: () => ref.read(settingsProvider.notifier).setPalette(p),
                  ),
                ),
            ],
          ),
        ),
        ListTile(
          title: const Text('Text size'),
          subtitle: Slider(
            value: app.fontScale,
            min: UiConstants.minFontScale,
            max: UiConstants.maxFontScale,
            divisions: 13,
            label: '${(app.fontScale * 100).round()}%',
            onChanged: (v) => ref.read(settingsProvider.notifier).setFontScale(v),
          ),
        ),

        _header('Transcription'),
        ListTile(
          leading: const Icon(Icons.translate),
          title: const Text('Default language'),
          subtitle: const Text('Auto-detect suits most recordings'),
          trailing: DropdownButton<String>(
            value: s.defaultLanguage,
            underline: const SizedBox.shrink(),
            items: [
              for (final e in LanguageOptions.labels.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => _set(() => s.setDefaultLanguage(v ?? 'auto')),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.spellcheck),
          title: const Text('Default vocabulary hints'),
          subtitle: Text(s.defaultVocabHint.isEmpty ? 'None' : s.defaultVocabHint,
              maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: _editVocab,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.video_file_outlined),
          title: const Text('Keep original videos'),
          subtitle: const Text('Off saves space: only the compressed audio is kept'),
          value: s.keepOriginalVideo,
          onChanged: (v) => _set(() => s.setKeepOriginalVideo(v)),
        ),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: Text('Groq API key: ${s.groqKeyOverride.isEmpty ? 'built-in' : 'your own'}'),
          subtitle: Text(_keyMessage ?? 'Use your own free key if the shared quota runs out'),
          onTap: _editKey,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Test key', icon: const Icon(Icons.network_check), onPressed: _testKey),
            if (s.groqKeyOverride.isNotEmpty)
              IconButton(
                tooltip: 'Use built-in key',
                icon: const Icon(Icons.restart_alt),
                onPressed: () async {
                  await _set(() => s.setGroqKeyOverride(''));
                  if (mounted) setState(() => _keyMessage = 'Using the built-in key');
                },
              ),
          ]),
        ),
        ListTile(
          leading: const Icon(Icons.battery_saver_outlined),
          title: const Text('Allow background work'),
          subtitle: const Text('Stops Android from pausing long transcriptions'),
          onTap: () => Permission.ignoreBatteryOptimizations.request(),
        ),

        _header('Reading & sharing'),
        SwitchListTile(
          secondary: const Icon(Icons.schedule),
          title: const Text('Show timestamps'),
          subtitle: const Text('In the transcript, exports and Send to AI'),
          value: s.showTimestamps,
          onChanged: (v) => _set(() => s.setShowTimestamps(v)),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.vertical_align_center),
          title: const Text('Follow playback'),
          subtitle: const Text('Scroll the transcript with the audio'),
          value: s.autoScrollTranscript,
          onChanged: (v) => _set(() => s.setAutoScrollTranscript(v)),
        ),
        ListTile(
          leading: const Icon(Icons.call_split),
          title: const Text('Send to AI: split long transcripts'),
          subtitle: Text('Parts of up to ${(maxChars / 1000).round()}k characters'),
          trailing: DropdownButton<int>(
            value: const [20000, 50000, 100000, 200000].contains(maxChars) ? maxChars : 100000,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: 20000, child: Text('20k')),
              DropdownMenuItem(value: 50000, child: Text('50k')),
              DropdownMenuItem(value: 100000, child: Text('100k')),
              DropdownMenuItem(value: 200000, child: Text('200k')),
            ],
            onChanged: (v) => _set(() => s.setSendToAiMaxChars(v ?? 100000)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.auto_awesome_outlined),
          title: const Text('Prompt presets'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.presets),
        ),

        _header('Library'),
        ListTile(
          leading: const Icon(Icons.folder_outlined),
          title: const Text('Folders'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.folders),
        ),
        ListTile(
          leading: const Icon(Icons.insights),
          title: const Text('Insights'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.stats),
        ),

        _header('Notifications'),
        SwitchListTile(
          secondary: const Icon(Icons.notifications_outlined),
          title: const Text('Notifications'),
          subtitle: const Text('When a transcript is ready or fails, and app news'),
          value: s.notificationsEnabled,
          onChanged: (v) async {
            await _set(() => s.setNotificationsEnabled(v));
            await ref.read(messagingServiceProvider).setEnabled(v);
          },
        ),

        _header('About'),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('About Scribe'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.about),
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.privacy),
        ),
        const Divider(),
        ListTile(
          leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
          title: Text('Sign out', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          onTap: _signOut,
        ),
        ListTile(
          leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
          title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          subtitle: const Text('Removes all your data permanently'),
          onTap: _deleteAccount,
        ),
      ]),
    );
  }
}

/// Circle preview of a palette: background half + accent half.
class _PaletteSwatch extends StatelessWidget {
  const _PaletteSwatch({required this.palette, required this.selected, required this.onTap});
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = palette.scheme(Theme.of(context).brightness);
    final outline = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '${palette.label} theme',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? outline.primary : outline.outlineVariant,
                width: selected ? 3 : 1,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const [0.5, 0.5],
                colors: [scheme.surfaceContainerHigh, scheme.primary],
              ),
            ),
          ),
          const SizedBox(height: LayoutConstants.smallGap),
          Text(palette.label, style: Theme.of(context).textTheme.labelSmall),
        ]),
      ),
    );
  }
}
