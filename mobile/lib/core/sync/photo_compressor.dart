import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class CompressedPhotoResult {
  const CompressedPhotoResult({
    required this.filePath,
    required this.originalBytes,
    required this.compressedBytes,
  });

  final String filePath;
  final int originalBytes;
  final int compressedBytes;

  String get originalSizeLabel => formatBytes(originalBytes);
  String get compressedSizeLabel => formatBytes(compressedBytes);

  static String formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).round()} KB';
    }
    return '$bytes B';
  }
}

/// Compresses field photos on-device to WebP (max 1280px, quality 75%, ~100–200 KB)
/// and stores them in the persistent offline_photos directory so OS temp cleanup never deletes queued uploads.
class PhotoCompressor {
  static const _uuid = Uuid();

  static Future<Directory> _offlinePhotosDir() async {
    final docDir = await getApplicationDocumentsDirectory();
    final target = Directory(p.join(docDir.path, 'offline_photos'));
    if (!await target.exists()) {
      await target.create(recursive: true);
    }
    return target;
  }

  static Future<CompressedPhotoResult> compressToWebP(String sourcePath) async {
    final srcFile = File(sourcePath);
    final originalBytes = await srcFile.length();
    final dir = await _offlinePhotosDir();
    final targetPath = p.join(dir.path, '${_uuid.v4()}.webp');

    try {
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) {
        final compressed = await FlutterImageCompress.compressAndGetFile(
          sourcePath,
          targetPath,
          format: CompressFormat.webp,
          minWidth: 1280,
          minHeight: 1280,
          quality: 75,
          keepExif: false,
        );
        if (compressed != null) {
          final outLen = await File(compressed.path).length();
          return CompressedPhotoResult(
            filePath: compressed.path,
            originalBytes: originalBytes,
            compressedBytes: outLen,
          );
        }
      }
    } catch (_) {
      // Fallback below for desktop/unsupported platform engines
    }

    // Fallback: persist copy so offline queue path always exists cleanly
    final ext = p.extension(sourcePath).isNotEmpty ? p.extension(sourcePath) : '.jpg';
    final fallbackPath = p.join(dir.path, '${_uuid.v4()}$ext');
    await srcFile.copy(fallbackPath);
    final outLen = await File(fallbackPath).length();
    return CompressedPhotoResult(
      filePath: fallbackPath,
      originalBytes: originalBytes,
      compressedBytes: outLen,
    );
  }

  static Future<int> clearSyncedLocalPhotos(Set<String> protectedPaths) async {
    try {
      final dir = await _offlinePhotosDir();
      int removed = 0;
      await for (final entity in dir.list()) {
        if (entity is File && !protectedPaths.contains(entity.path)) {
          await entity.delete();
          removed++;
        }
      }
      return removed;
    } catch (_) {
      return 0;
    }
  }
}
