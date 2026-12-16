import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/attachment.dart';
import '../../providers/job_providers.dart';
import '../../providers/transcript_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/empty_state.dart';

/// Whiteboard/slide photos attached to a transcript.
class PhotosTab extends ConsumerWidget {
  const PhotosTab({super.key, required this.transcriptId});
  final String transcriptId;

  Future<void> _add(BuildContext context, WidgetRef ref, {required bool camera}) async {
    final images = ref.read(imageServiceProvider);
    final repo = ref.read(attachmentRepositoryProvider);
    try {
      final files = camera
          ? [?await images.pickFromCamera()]
          : await images.pickFromGallery();
      for (final f in files.take(ImageConstants.maxPick)) {
        await repo.add(transcriptId, f);
      }
      if (files.isNotEmpty && context.mounted) {
        showSnack(context, files.length == 1 ? 'Photo added' : '${files.length} photos added');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e));
    }
  }

  void _chooseSource(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take photo'),
            onTap: () {
              Navigator.pop(sheet);
              _add(context, ref, camera: true);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () {
              Navigator.pop(sheet);
              _add(context, ref, camera: false);
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(attachmentsProvider(transcriptId));
    final wide = MediaQuery.sizeOf(context).width >= LayoutConstants.compactMaxWidth;
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorView(message: friendlyError(e)),
      data: (list) {
        if (list.isEmpty) {
          return EmptyState(
            icon: Icons.add_a_photo_outlined,
            title: 'No photos',
            message: 'Attach photos of the whiteboard or slides. They are backed up with the transcript.',
            actionLabel: 'Add photo',
            onAction: () => _chooseSource(context, ref),
          );
        }
        return Stack(children: [
          GridView.builder(
            padding: const EdgeInsets.fromLTRB(LayoutConstants.gap, LayoutConstants.gap, LayoutConstants.gap, 160),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: wide ? LayoutConstants.photoGridColumnsWide : LayoutConstants.photoGridColumns,
              mainAxisSpacing: LayoutConstants.smallGap,
              crossAxisSpacing: LayoutConstants.smallGap,
            ),
            itemCount: list.length,
            itemBuilder: (_, i) => _PhotoTile(
              attachment: list[i],
              onTap: () => context.push(Routes.photoViewer(transcriptId, i)),
            ),
          ),
          Positioned(
            left: UiConstants.fieldGap,
            bottom: UiConstants.fieldGap,
            child: FloatingActionButton.small(
              heroTag: 'add-photo',
              tooltip: 'Add photo',
              onPressed: () => _chooseSource(context, ref),
              child: const Icon(Icons.add_a_photo_outlined),
            ),
          ),
        ]);
      },
    );
  }
}

class _PhotoTile extends ConsumerWidget {
  const _PhotoTile({required this.attachment, required this.onTap});
  final Attachment attachment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = attachment;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: a.caption ?? 'Photo',
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Stack(fit: StackFit.expand, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(LayoutConstants.gap),
            child: AttachmentImage(attachment: a, fit: BoxFit.cover),
          ),
          if (a.uploadState != UploadState.uploaded)
            Positioned(
              right: LayoutConstants.smallGap,
              top: LayoutConstants.smallGap,
              child: a.uploadState == UploadState.failed
                  ? IconButton.filledTonal(
                      tooltip: 'Upload failed, retry',
                      icon: Icon(Icons.cloud_off, color: scheme.error, size: 18),
                      onPressed: () => ref.read(attachmentRepositoryProvider).retryUpload(a),
                    )
                  : CircleAvatar(
                      radius: 12,
                      backgroundColor: scheme.surface,
                      child: const Icon(Icons.cloud_upload_outlined, size: 14),
                    ),
            ),
        ]),
      ),
    );
  }
}

/// Local file when present (offline, instant), otherwise the cached URL.
class AttachmentImage extends StatelessWidget {
  const AttachmentImage({super.key, required this.attachment, this.fit = BoxFit.contain});
  final Attachment attachment;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final local = attachment.localPath;
    if (local != null && File(local).existsSync()) {
      return Image.file(File(local), fit: fit, cacheWidth: fit == BoxFit.cover ? 400 : null);
    }
    final url = attachment.downloadUrl;
    if (url == null) return const ColoredBox(color: Colors.black12, child: Icon(Icons.broken_image_outlined));
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      placeholder: (_, _) => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      errorWidget: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }
}
