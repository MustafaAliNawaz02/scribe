import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../models/app_exception.dart';
import '../utils/constants.dart';

/// Picks and compresses images (camera or gallery).
class ImageService {
  ImageService([ImagePicker? picker]) : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;

  Future<File?> pickFromCamera() async {
    final x = await _picker.pickImage(source: ImageSource.camera);
    return x == null ? null : File(x.path);
  }

  Future<List<File>> pickFromGallery() async {
    final list = await _picker.pickMultiImage(limit: ImageConstants.maxPick);
    return list.map((x) => File(x.path)).toList();
  }

  /// JPEG, longest edge [maxEdge], quality 80, written to [targetPath].
  Future<File> compress(File source, String targetPath,
      {int maxEdge = ImageConstants.maxEdge}) async {
    await Directory(p.dirname(targetPath)).create(recursive: true);
    final out = await FlutterImageCompress.compressAndGetFile(
      source.path,
      targetPath,
      minWidth: maxEdge,
      minHeight: maxEdge,
      quality: ImageConstants.jpegQuality,
      format: CompressFormat.jpeg,
    );
    if (out == null) throw const MediaProcessingException('Could not process this image');
    return File(out.path);
  }
}
