import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/folder.dart';
import '../providers/db_providers.dart';
import '../utils/constants.dart';
import '../utils/error_mapper.dart';
import '../utils/validators.dart';

/// Create (folder == null) or edit a folder. Returns the saved folder.
Future<Folder?> showFolderDialog(BuildContext context, WidgetRef ref, {Folder? folder}) =>
    showDialog<Folder>(context: context, builder: (_) => _FolderDialog(folder: folder));

class _FolderDialog extends ConsumerStatefulWidget {
  const _FolderDialog({this.folder});
  final Folder? folder;

  @override
  ConsumerState<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends ConsumerState<_FolderDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.folder?.name ?? '');
  late final _hint = TextEditingController(text: widget.folder?.vocabularyHint ?? '');
  late int _color = widget.folder?.color ?? 0;
  late String _language = widget.folder?.defaultLanguage ?? 'auto';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _hint.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(folderRepositoryProvider);
    try {
      final existing = widget.folder;
      Folder saved;
      if (existing == null) {
        saved = await repo.create(
            name: _name.text, color: _color, vocabularyHint: _hint.text, defaultLanguage: _language);
      } else {
        await repo.update(existing,
            name: _name.text, color: _color, vocabularyHint: _hint.text, defaultLanguage: _language);
        saved = (await repo.getById(existing.id))!;
      }
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.folder == null ? 'New folder' : 'Edit folder'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextFormField(
              controller: _name,
              autofocus: widget.folder == null,
              maxLength: DataConstants.folderNameMax,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Name is required' : null,
            ),
            const Text('Colour'),
            const SizedBox(height: LayoutConstants.gap),
            Wrap(spacing: LayoutConstants.gap, runSpacing: LayoutConstants.gap, children: [
              for (var i = 0; i < FolderColors.all.length; i++)
                Semantics(
                  label: 'Colour ${i + 1}',
                  selected: i == _color,
                  button: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = i),
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: FolderColors.all[i],
                      child: i == _color ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: UiConstants.fieldGap),
            DropdownButtonFormField<String>(
              initialValue: _language,
              decoration: const InputDecoration(labelText: 'Default language'),
              items: [
                for (final e in LanguageOptions.labels.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _language = v ?? 'auto'),
            ),
            const SizedBox(height: UiConstants.fieldGap),
            TextFormField(
              controller: _hint,
              maxLength: DataConstants.vocabularyHintMax,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Vocabulary hints (optional)',
                helperText: 'Names and jargon used in this folder\'s recordings',
              ),
              validator: (v) => Validators.maxLength(v, DataConstants.vocabularyHintMax, 'Hints'),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
