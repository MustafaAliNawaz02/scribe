import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../../models/attachment.dart';
import '../../providers/job_providers.dart';
import '../../providers/transcript_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/dialogs.dart';

/// Full-screen, pinch-to-zoom, swipe between a transcript's photos.
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({super.key, required this.transcriptId, required this.initialIndex});
  final String transcriptId;
  final int initialIndex;

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen> {
  late int _index = widget.initialIndex;
  late final _pages = PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  ImageProvider _provider(Attachment a) {
    final local = a.localPath;
    if (local != null && File(local).existsSync()) return FileImage(File(local));
    return CachedNetworkImageProvider(a.downloadUrl ?? '');
  }

  Future<void> _caption(Attachment a) async {
    final text = await textInputDialog(context,
        title: 'Caption',
        initial: a.caption ?? '',
        maxLength: ImageConstants.captionMax,
        label: 'Caption (optional)');
    if (text == null || !mounted) return;
    try {
      await ref.read(attachmentRepositoryProvider).setCaption(a, text);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _delete(Attachment a, int remaining) async {
    final ok = await confirmDialog(context, title: 'Delete photo?', message: 'It is also removed from the cloud.');
    if (!ok || !mounted) return;
    await ref.read(attachmentRepositoryProvider).delete(a);
    if (mounted && remaining <= 1) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(attachmentsProvider(widget.transcriptId)).value ?? const <Attachment>[];
    if (list.isEmpty) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    final index = _index.clamp(0, list.length - 1);
    final current = list[index];
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        title: Text('${index + 1} / ${list.length}'),
        actions: [
          IconButton(tooltip: 'Edit caption', icon: const Icon(Icons.edit_outlined), onPressed: () => _caption(current)),
          IconButton(
            tooltip: 'Delete photo',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(current, list.length),
          ),
        ],
      ),
      body: Stack(children: [
        PhotoViewGallery.builder(
          pageController: _pages,
          itemCount: list.length,
          onPageChanged: (i) => setState(() => _index = i),
          builder: (_, i) => PhotoViewGalleryPageOptions(
            imageProvider: _provider(list[i]),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 4,
            heroAttributes: PhotoViewHeroAttributes(tag: list[i].id),
          ),
          loadingBuilder: (_, _) => const Center(child: CircularProgressIndicator()),
        ),
        if ((current.caption ?? '').isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: Colors.black54,
              padding: const EdgeInsets.all(UiConstants.fieldGap),
              child: SafeArea(
                top: false,
                child: Text(current.caption!, style: const TextStyle(color: Colors.white)),
              ),
            ),
          ),
      ]),
    );
  }
}
