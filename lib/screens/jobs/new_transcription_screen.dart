import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../models/enums.dart';
import '../../providers/auth_providers.dart';
import '../../providers/db_providers.dart';
import '../../providers/job_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../utils/validators.dart';

/// Bare-minimum New transcription form (real UI comes later).
class NewTranscriptionScreen extends ConsumerStatefulWidget {
  const NewTranscriptionScreen({super.key});

  @override
  ConsumerState<NewTranscriptionScreen> createState() => _NewTranscriptionScreenState();
}

class _NewTranscriptionScreenState extends ConsumerState<NewTranscriptionScreen> {
  static const _languages = ['auto', 'en', 'ur'];

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _hint = TextEditingController();
  PlatformFile? _file;
  String _language = 'auto';
  String? _folderId;
  double? _importProgress;

  @override
  void initState() {
    super.initState();
    _language = ref.read(settingsServiceProvider).defaultLanguage;
  }

  @override
  void dispose() {
    _title.dispose();
    _hint.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(
        type: FileType.custom, allowedExtensions: MediaExtensions.allowed);
    if (f == null) return;
    setState(() {
      _file = f;
      if (_title.text.isEmpty) _title.text = p.basenameWithoutExtension(f.name);
    });
  }

  Future<void> _start() async {
    final file = _file;
    if (file?.path == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose a file first')));
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _importProgress = 0);
    try {
      final ext = p.extension(file!.name).replaceFirst('.', '').toLowerCase();
      final t = await ref.read(jobServiceProvider).createJob(
            sourcePath: file.path!,
            originalFileName: file.name,
            title: _title.text,
            sourceType: MediaExtensions.video.contains(ext) ? SourceType.videoFile : SourceType.audioFile,
            language: _language,
            folderId: _folderId,
            vocabularyHint: _hint.text.trim().isEmpty ? null : _hint.text.trim(),
            onImportProgress: (v) {
              if (mounted) setState(() => _importProgress = v);
            },
          );
      if (mounted) context.pushReplacement(Routes.transcript(t.id));
    } catch (e) {
      if (mounted) {
        setState(() => _importProgress = null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final folders = ref.watch(foldersStreamProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('New transcription')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(UiConstants.pagePadding), children: [
          OutlinedButton(
              onPressed: _importProgress == null ? _pick : null,
              child: Text(_file == null ? 'Choose audio/video file' : '${_file!.name} (${((_file!.path == null ? 0 : File(_file!.path!).lengthSync()) / 1e6).toStringAsFixed(1)} MB)')),
          const SizedBox(height: UiConstants.fieldGap),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Title'),
            validator: Validators.title,
          ),
          const SizedBox(height: UiConstants.fieldGap),
          DropdownButtonFormField<String>(
            initialValue: _language,
            decoration: const InputDecoration(labelText: 'Language'),
            items: [for (final l in _languages) DropdownMenuItem(value: l, child: Text(l))],
            onChanged: (v) => setState(() => _language = v ?? 'auto'),
          ),
          const SizedBox(height: UiConstants.fieldGap),
          DropdownButtonFormField<String?>(
            initialValue: _folderId,
            decoration: const InputDecoration(labelText: 'Folder'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('No folder')),
              for (final f in folders) DropdownMenuItem<String?>(value: f.id, child: Text(f.name)),
            ],
            onChanged: (v) => setState(() => _folderId = v),
          ),
          const SizedBox(height: UiConstants.fieldGap),
          TextFormField(
            controller: _hint,
            maxLength: DataConstants.vocabularyHintMax,
            decoration: const InputDecoration(labelText: 'Vocabulary hint (optional)'),
          ),
          if (_importProgress != null) LinearProgressIndicator(value: _importProgress),
          const SizedBox(height: UiConstants.fieldGap),
          FilledButton(onPressed: _importProgress == null ? _start : null, child: const Text('Start')),
        ]),
      ),
    );
  }
}
