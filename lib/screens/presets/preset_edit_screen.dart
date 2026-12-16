import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/prompt_preset.dart';
import '../../providers/db_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/dialogs.dart';

/// Create ([presetId] == null) or edit a prompt preset.
class PresetEditScreen extends ConsumerStatefulWidget {
  const PresetEditScreen({super.key, this.presetId});
  final String? presetId;

  @override
  ConsumerState<PresetEditScreen> createState() => _PresetEditScreenState();
}

class _PresetEditScreenState extends ConsumerState<PresetEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _body = TextEditingController();
  PromptPreset? _existing;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.presetId;
    if (id != null) {
      _existing = await ref.read(presetRepositoryProvider).getById(id);
      _name.text = _existing?.name ?? '';
      _body.text = _existing?.body ?? '';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _name.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final repo = ref.read(presetRepositoryProvider);
    try {
      final existing = _existing;
      if (existing == null) {
        await repo.create(_name.text, _body.text);
      } else {
        await repo.update(existing, _name.text, _body.text);
      }
      if (mounted) {
        setState(() => _dirty = false);
        showSnack(context, 'Preset saved');
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, friendlyError(e));
      }
    }
  }

  Future<void> _delete() async {
    final p = _existing;
    if (p == null) return;
    final ok = await confirmDialog(context, title: 'Delete "${p.name}"?', message: 'This preset will be removed.');
    if (!ok || !mounted) return;
    await ref.read(presetRepositoryProvider).delete(p.id);
    if (!mounted) return;
    setState(() => _dirty = false);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.presetId == null;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await confirmDialog(context,
            title: 'Discard changes?', message: 'Your edits to this preset are not saved.', confirmLabel: 'Discard');
        if (discard && context.mounted) {
          setState(() => _dirty = false);
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isNew ? 'New preset' : 'Edit preset'),
          actions: [
            if (!isNew)
              IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : !isNew && _existing == null
                ? const Center(child: Text('This preset no longer exists.'))
                : Form(
                    key: _formKey,
                    onChanged: () {
                      if (!_dirty) setState(() => _dirty = true);
                    },
                    child: ListView(padding: const EdgeInsets.all(UiConstants.fieldGap), children: [
                      TextFormField(
                        controller: _name,
                        maxLength: DataConstants.presetNameMax,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Name is required' : null,
                      ),
                      const SizedBox(height: LayoutConstants.gap),
                      TextFormField(
                        controller: _body,
                        maxLength: DataConstants.presetBodyMax,
                        minLines: 8,
                        maxLines: 20,
                        decoration: const InputDecoration(
                          labelText: 'Instructions',
                          alignLabelWithHint: true,
                          helperText: 'Placed before the transcript when you use Send to AI.',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final len = (v ?? '').trim().length;
                          if (len < DataConstants.presetBodyMin) {
                            return 'At least ${DataConstants.presetBodyMin} characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: UiConstants.fieldGap),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Save'),
                      ),
                    ]),
                  ),
      ),
    );
  }
}
