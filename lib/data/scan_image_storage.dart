import 'dart:io';
import 'package:path_provider/path_provider.dart';
// ignore: depend_on_referenced_packages
import 'package:path/path.dart' as p;

/// Mengelola penyimpanan permanen foto hasil pindai yang dikonfirmasi pengguna.
class ScanImageStorage {
  static const String _folderName = 'scan_images';

  final Future<Directory> Function()? _directoryProvider;

  ScanImageStorage({Future<Directory> Function()? directoryProvider})
      : _directoryProvider = directoryProvider;

  Future<Directory> _getStorageDir() async {
    final baseDir = _directoryProvider != null
        ? await _directoryProvider()
        : await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(baseDir.path, _folderName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Menyalin foto dari [sourcePath] ke direktori permanen aplikasi.
  /// Mengembalikan path baru, atau [sourcePath] jika file sumber tidak ditemukan.
  Future<String> saveImage(String sourcePath, String id) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) return sourcePath;

    final storageDir = await _getStorageDir();
    final ext = p.extension(sourcePath).isNotEmpty
        ? p.extension(sourcePath)
        : '.jpg';
    final targetPath = p.join(storageDir.path, '$id$ext');

    if (p.normalize(sourcePath) == p.normalize(targetPath)) {
      return targetPath;
    }

    await sourceFile.copy(targetPath);
    return targetPath;
  }

  /// Menghapus foto yang tersimpan di direktori permanen (aman jika file tidak ada).
  Future<void> deleteImage(String imagePath) async {
    try {
      final storageDir = await _getStorageDir();
      final normalizedTarget = p.normalize(imagePath);
      final normalizedDir = p.normalize(storageDir.path);

      // Hanya hapus file yang berada di dalam folder scan_images milik aplikasi
      if (normalizedTarget.startsWith(normalizedDir)) {
        final file = File(normalizedTarget);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (_) {
      // Abaikan error hapus file agar penghapusan record database tetap berjalan
    }
  }

  /// Menghapus seluruh foto di direktori scan_images.
  Future<void> deleteAllImages() async {
    try {
      final storageDir = await _getStorageDir();
      if (await storageDir.exists()) {
        await for (final entity in storageDir.list()) {
          if (entity is File) {
            await entity.delete();
          }
        }
      }
    } catch (_) {
      // Abaikan error cleanup file
    }
  }
}
