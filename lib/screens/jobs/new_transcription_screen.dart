import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../models/enums.dart';
import '../../models/folder.dart';
import '../../providers/auth_providers.dart';
import '../../providers/db_providers.dart';
import '../../providers/job_providers.dart';
import '../../screens/transcript/info_tab.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../utils/validators.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/folder_dialog.dart';
import '../../widgets/transcript_actions.dart';

/// Pick (or receive) an audio/video file and start transcribing it.
class NewTranscriptionScreen extends ConsumerStatefulWidget {
  const NewTranscriptionScreen({super.key, this.initialPath, this.source});

  /// A file shared from another app (`/new?path=...&source=shared`).
  final String? initialPath;
  final String? source;

  @override
  ConsumerState<NewTranscriptionScreen> createState() => _NewTranscriptionScreenState();
}

class _NewTranscriptionScreenState extends ConsumerState<NewTranscriptionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _hint = TextEditingController();
  final _tags = TextEditingController();
  String? _path;
  String? _name;
  int _size = 0;
  String _language = 'auto';
  String? _folderId;
  double? _importProgress;

  bool get _shared => widget.source == 'shared';
  bool get _busy => _importProgress != null;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsServiceProvider);
    _language = settings.defaultLanguage;
    _hint.text = settings.defaultVocabHint;
    final initial = widget.initialPath;
    if (initial != null) _setFile(initial, p.basename(initial));
  }

  @override
  void dispose() {
    _title.dispose();
    _hint.dispose();
    _tags.dispose();
    super.dispose();
  }

  static String _ext(String name) => p.extension(name).replaceFirst('.', '').toLowerCase();

  void _setFile(String path, String name) {
    final file = File(path);
    _path = path;
    _name = name;
    _size = file.existsSync() ? file.lengthSync() : 0;
    if (_title.text.isEmpty) _title.text = p.basenameWithoutExtension(name);
  }

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: MediaExtensions.allowed);
    if (f?.path == null) return;
    setState(() => _setFile(f!.path!, f.name));
  }

  /// Choosing a folder fills in its default language and hints.
  void _selectFolder(String? id, List<Folder> folders) {
    setState(() {
      _folderId = id;
      final f = folders.where((f) => f.id == id).firstOrNull;
      if (f == null) return;
      if (f.defaultLanguage != null) _language = f.defaultLanguage!;
      if ((f.vocabularyHint ?? '').isNotEmpty) _hint.text = f.vocabularyHint!;
    });
  }

  Future<void> _start() async {
    final path = _path;
    if (path == null) {
      showSnack(context, 'Choose a file first');
      return;
    }
    if (!MediaExtensions.allowed.contains(_ext(_name!))) {
      showSnack(context, 'Scribe can\'t read .${_ext(_name!)} files. Use an audio or video file.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _importProgress = 0);
    try {
      final isVideo = MediaExtensions.video.contains(_ext(_name!));
      final t = await ref.read(jobServiceProvider).createJob(
            sourcePath: path,
            originalFileName: _name!,
            title: _title.text.trim(),
            sourceType: _shared ? SourceType.shared : (isVideo ? SourceType.videoFile : SourceType.audioFile),
            language: _language,
            folderId: _folderId,
            vocabularyHint: _hint.text.trim().isEmpty ? null : _hint.text.trim(),
            tags: parseTags(_tags.text),
            onImportProgress: (v) {
              if (mounted) setState(() => _importProgress = v);
            },
          );
      if (mounted) context.pushReplacement(Routes.transcript(t.id));
    } catch (e) {
      if (mounted) {
        setState(() => _importProgress = null);
        showSnack(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final folders = ref.watch(foldersStreamProvider).value ?? const <Folder>[];
    final theme = Theme.of(context);
    final isVideo = _name != null && MediaExtensions.video.contains(_ext(_name!));

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(_shared ? 'Transcribe shared file' : 'New transcription')),
        body: Form(
          key: _formKey,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: LayoutConstants.compactMaxWidth),
              child: ListView(padding: const EdgeInsets.all(UiConstants.fieldGap), children: [
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(UiConstants.fieldGap),
                    leading: Icon(
                      _name == null ? Icons.upload_file : (isVideo ? Icons.movie_outlined : Icons.audio_file_outlined),
                      size: 36,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(_name ?? 'Choose an audio or video file'),
                    subtitle: Text(_name == null
                        ? 'MP3, M4A, WAV, OGG, MP4, MKV and more. Any length.'
                        : '${InfoTab.sizeLabel(_size)}${isVideo ? ' · only the audio is used' : ''}'),
                    trailing: TextButton(
                      onPressed: _busy ? null : _pick,
                      child: Text(_name == null ? 'Browse' : 'Change'),
                    ),
                    onTap: _busy ? null : _pick,
                  ),
                ),
                const SizedBox(height: UiConstants.fieldGap),
                TextFormField(
                  controller: _title,
                  enabled: !_busy,
                  maxLength: 120,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
                  validator: Validators.title,
                ),
                const SizedBox(height: LayoutConstants.gap),
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      // A just-created folder may not be in the stream yet.
                      key: ValueKey('folder-$_folderId-${folders.length}'),
                      initialValue: folders.any((f) => f.id == _folderId) ? _folderId : null,
                      decoration: const InputDecoration(labelText: 'Folder', border: OutlineInputBorder()),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('No folder')),
                        for (final f in folders)
                          DropdownMenuItem<String?>(
                            value: f.id,
                            child: Row(children: [
                              Icon(Icons.folder, size: 18, color: FolderColors.of(f.color)),
                              const SizedBox(width: LayoutConstants.gap),
                              Text(f.name),
                            ]),
                          ),
                      ],
                      onChanged: _busy ? null : (v) => _selectFolder(v, folders),
                    ),
                  ),
                  IconButton(
                    tooltip: 'New folder',
                    icon: const Icon(Icons.create_new_folder_outlined),
                    onPressed: _busy
                        ? null
                        : () async {
                            final f = await showFolderDialog(context, ref);
                            if (f != null) _selectFolder(f.id, [f]);
                          },
                  ),
                ]),
                const SizedBox(height: UiConstants.fieldGap),
                DropdownButtonFormField<String>(
                  key: ValueKey('lang-$_language'),
                  initialValue: _language,
                  decoration: const InputDecoration(
                    labelText: 'Spoken language',
                    helperText: LanguageOptions.hint,
                    helperMaxLines: 3,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final e in LanguageOptions.labels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: _busy ? null : (v) => setState(() => _language = v ?? 'auto'),
                ),
                const SizedBox(height: UiConstants.fieldGap),
                TextFormField(
                  controller: _hint,
                  enabled: !_busy,
                  maxLength: DataConstants.vocabularyHintMax,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Vocabulary hints (optional)',
                    helperText: 'Names and technical terms in the recording',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: LayoutConstants.gap),
                TextFormField(
                  controller: _tags,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Tags (optional)',
                    helperText: 'Separate with commas',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => Validators.tags(parseTags(v ?? '')),
                ),
                const SizedBox(height: UiConstants.pagePadding),
                if (_busy) ...[
                  Text('Copying file…', style: theme.textTheme.bodySmall),
                  const SizedBox(height: LayoutConstants.smallGap),
                  LinearProgressIndicator(value: _importProgress == 0 ? null : _importProgress),
                  const SizedBox(height: UiConstants.fieldGap),
                ],
                FilledButton.icon(
                  onPressed: _busy ? null : _start,
                  icon: const Icon(Icons.graphic_eq),
                  label: const Text('Start transcribing'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
