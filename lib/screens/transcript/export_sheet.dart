import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/prompt_preset.dart';
import '../../models/transcript.dart';
import '../../providers/auth_providers.dart';
import '../../providers/db_providers.dart';
import '../../services/export_service.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/dialogs.dart';

final exportServiceProvider = Provider((ref) => ExportService());

/// Export as TXT / Markdown / SRT / VTT / PDF, or copy the plain text.
Future<void> showExportSheet(BuildContext context, WidgetRef ref, Transcript t) {
  const formats = [
    (ExportFormat.txt, Icons.description_outlined, 'Text (.txt)'),
    (ExportFormat.md, Icons.notes, 'Markdown (.md)'),
    (ExportFormat.pdf, Icons.picture_as_pdf_outlined, 'PDF'),
    (ExportFormat.srt, Icons.subtitles_outlined, 'Subtitles (.srt)'),
    (ExportFormat.vtt, Icons.closed_caption_outlined, 'Web subtitles (.vtt)'),
  ];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.copy),
          title: const Text('Copy text'),
          onTap: () async {
            Navigator.pop(sheet);
            final segs = await ref.read(transcriptRepositoryProvider).segments(t.id);
            final text = ExportService.buildTxt(t, segs,
                timestamps: ref.read(settingsServiceProvider).showTimestamps);
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) showSnack(context, 'Transcript copied');
          },
        ),
        const Divider(),
        for (final (format, icon, label) in formats)
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () {
              Navigator.pop(sheet);
              _export(context, ref, t, format);
            },
          ),
      ]),
    ),
  );
}

Future<void> _export(BuildContext context, WidgetRef ref, Transcript t, ExportFormat format) async {
  try {
    final segs = await ref.read(transcriptRepositoryProvider).segments(t.id);
    final service = ref.read(exportServiceProvider);
    final file = await service.writeExport(t, segs, format,
        timestamps: ref.read(settingsServiceProvider).showTimestamps);
    await service.shareFile(file);
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(e));
  }
}

/// Pick a preset, then hand the prompt + transcript to the user's AI app via
/// the share sheet. Long transcripts are split into numbered parts.
Future<void> showSendToAiSheet(BuildContext context, WidgetRef ref, Transcript t) async {
  final presets = ref.read(presetsStreamProvider).value ?? const <PromptPreset>[];
  final chosen = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.75),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: UiConstants.fieldGap),
            child: Text('Send to AI', style: Theme.of(sheet).textTheme.titleMedium),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(UiConstants.fieldGap, LayoutConstants.smallGap, UiConstants.fieldGap, 0),
            child: Text('Choose what you want, then pick ChatGPT, Gemini, Claude or any app in the share sheet.'),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final p in presets)
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(p.name),
                  subtitle: Text(p.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(sheet, p.body),
                ),
              ListTile(
                leading: const Icon(Icons.short_text),
                title: const Text('Transcript only'),
                subtitle: const Text('No instructions, just the text'),
                onTap: () => Navigator.pop(sheet, ''),
              ),
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Manage presets'),
                onTap: () {
                  Navigator.pop(sheet);
                  context.push(Routes.presets);
                },
              ),
            ]),
          ),
        ]),
      ),
    ),
  );
  if (chosen == null || !context.mounted) return;

  try {
    final settings = ref.read(settingsServiceProvider);
    final segs = await ref.read(transcriptRepositoryProvider).segments(t.id);
    final service = ref.read(exportServiceProvider);
    final parts = ExportService.buildSendToAi(
      t: t,
      segments: segs,
      presetBody: chosen,
      timestamps: settings.showTimestamps,
      maxChars: settings.sendToAiMaxChars,
    );
    if (parts.length == 1) {
      await service.shareText(parts.single);
      return;
    }
    if (context.mounted) await _showParts(context, service, parts);
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(e));
  }
}

/// Long transcripts: send part 1, wait for "OK", then part 2, ...
Future<void> _showParts(BuildContext context, ExportService service, List<String> parts) {
  return showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('Send in ${parts.length} parts'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(shrinkWrap: true, children: [
          const Text('This transcript is too long for one message. Send the parts in order in the '
              'same chat; the AI is asked to wait for the last part.'),
          const SizedBox(height: LayoutConstants.gap),
          for (var i = 0; i < parts.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Part ${i + 1}'),
              subtitle: Text('${(parts[i].length / 1000).toStringAsFixed(1)}k characters'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Copy part ${i + 1}',
                  icon: const Icon(Icons.copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: parts[i]));
                    if (dialog.mounted) showSnack(dialog, 'Part ${i + 1} copied');
                  },
                ),
                IconButton(
                  tooltip: 'Share part ${i + 1}',
                  icon: const Icon(Icons.share),
                  onPressed: () => service.shareText(parts[i]),
                ),
              ]),
            ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Done'))],
    ),
  );
}
