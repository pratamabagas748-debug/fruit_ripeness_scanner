import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Helper untuk menangani izin kamera.
class PermissionHelper {
  /// Minta izin kamera. Mengembalikan true jika diizinkan.
  /// Menangani kondisi ditolak dan ditolak permanen.
  static Future<bool> requestCameraPermission(BuildContext context) async {
    final status = await Permission.camera.status;

    if (status.isGranted) return true;

    if (status.isPermanentlyDenied) {
      // Izin ditolak permanen → arahkan ke pengaturan
      if (!context.mounted) return false;
      final shouldOpen = await _showSettingsDialog(context);
      if (shouldOpen) await openAppSettings();
      return false;
    }

    // Minta izin
    final result = await Permission.camera.request();

    if (result.isGranted) return true;

    if (result.isPermanentlyDenied) {
      if (!context.mounted) return false;
      final shouldOpen = await _showSettingsDialog(context);
      if (shouldOpen) await openAppSettings();
      return false;
    }

    // Ditolak (bukan permanen)
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Izin kamera diperlukan untuk memindai buah.'),
        duration: Duration(seconds: 3),
      ),
    );
    return false;
  }

  /// Dialog untuk mengarahkan pengguna ke pengaturan.
  static Future<bool> _showSettingsDialog(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Izin Kamera Diperlukan'),
        content: const Text(
          'Izin kamera telah ditolak secara permanen. '
          'Buka Pengaturan untuk mengaktifkan izin kamera secara manual.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
