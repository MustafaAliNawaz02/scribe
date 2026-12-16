import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../providers/auth_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../utils/validators.dart';

/// Bare settings: transcription defaults and Groq key override with Test.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _key = TextEditingController();
  String? _keyMessage;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _saveKey() async {
    final error = Validators.groqKey(_key.text);
    if (error != null) {
      setState(() => _keyMessage = error);
      return;
    }
    await ref.read(settingsServiceProvider).setGroqKeyOverride(_key.text);
    _key.clear();
    setState(() => _keyMessage = 'Saved');
  }

  Future<void> _testKey() async {
    setState(() => _keyMessage = 'Testing…');
    try {
      final models = await ref.read(groqServiceProvider).listModels();
      final ok = models.any((m) => m.id == GroqConstants.whisperModel);
      setState(() => _keyMessage = ok ? 'Key works' : 'Key works but ${GroqConstants.whisperModel} is not listed');
    } catch (e) {
      setState(() => _keyMessage = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsServiceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: StatefulBuilder(
        builder: (context, setLocal) => ListView(padding: const EdgeInsets.all(UiConstants.pagePadding), children: [
          DropdownButtonFormField<String>(
            initialValue: s.defaultLanguage,
            decoration: const InputDecoration(labelText: 'Default language'),
            items: [for (final l in const ['auto', 'en', 'ur']) DropdownMenuItem(value: l, child: Text(l))],
            onChanged: (v) async {
              await s.setDefaultLanguage(v ?? 'auto');
              setLocal(() {});
            },
          ),
          SwitchListTile(
            title: const Text('Keep original video'),
            value: s.keepOriginalVideo,
            onChanged: (v) async {
              await s.setKeepOriginalVideo(v);
              setLocal(() {});
            },
          ),
          SwitchListTile(
            title: const Text('Notifications'),
            value: s.notificationsEnabled,
            onChanged: (v) async {
              await s.setNotificationsEnabled(v);
              setLocal(() {});
            },
          ),
          const Divider(),
          Text('Groq API key (${s.groqKeyOverride.isEmpty ? 'built-in' : 'custom'})'),
          TextField(controller: _key, obscureText: true, decoration: const InputDecoration(labelText: 'Custom key')),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: _saveKey, child: const Text('Save')),
            OutlinedButton(onPressed: _testKey, child: const Text('Test')),
            OutlinedButton(
              onPressed: () async {
                await s.setGroqKeyOverride('');
                setState(() => _keyMessage = 'Reset to built-in');
              },
              child: const Text('Reset'),
            ),
          ]),
          if (_keyMessage != null) Text(_keyMessage!),
          const Divider(),
          OutlinedButton(
            onPressed: () => Permission.ignoreBatteryOptimizations.request(),
            child: const Text('Disable battery optimisation'),
          ),
        ]),
      ),
    );
  }
}
