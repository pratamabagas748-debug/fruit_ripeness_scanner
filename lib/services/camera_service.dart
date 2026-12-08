import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'classifier_service.dart';

/// Mengelola siklus hidup kamera, preview, stream real-time, dan pengambilan foto.
class CameraService {
  CameraController? _controller;
  bool _isDisposed = false;

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;
  bool get isStreaming => _controller?.value.isStreamingImages ?? false;
  int get sensorOrientation => _controller?.description.sensorOrientation ?? 0;

  /// Inisialisasi kamera belakang (atau kamera pertama yang tersedia).
  Future<void> initialize({
    ResolutionPreset resolution = ResolutionPreset.medium,
  }) async {
    await disposeController();
    _isDisposed = false;

    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw Exception('Kamera tidak tersedia pada perangkat ini.');
    }

    // Prioritaskan kamera belakang
    final selected = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    final controller = CameraController(
      selected,
      resolution,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    try {
      await controller.initialize();
      if (_isDisposed) {
        await controller.dispose();
        return;
      }
      _controller = controller;
    } catch (e) {
      await controller.dispose();
      throw Exception('Gagal menginisialisasi kamera: $e');
    }
  }

  /// Mulai stream frame kamera untuk inferensi real-time.
  Future<void> startStream(void Function(CameraImage image) onFrame) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isStreamingImages) return;

    await controller.startImageStream(onFrame);
  }

  /// Hentikan stream frame kamera secara aman.
  Future<void> stopStream() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!controller.value.isStreamingImages) return;

    try {
      await controller.stopImageStream();
    } catch (_) {
      // Abaikan error saat kamera sedang dilepas/ditutup
    }
  }

  /// Ambil foto dari preview kamera saat ini (menghentikan stream terlebih dahulu).
  Future<XFile?> takePicture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return null;

    if (controller.value.isStreamingImages) {
      await stopStream();
    }
    return controller.takePicture();
  }

  /// Konversi [CameraImage] menjadi [CameraFrameData] yang aman dikirim ke Isolate.
  static CameraFrameData toFrameData(
    CameraImage image, {
    required int sensorOrientation,
  }) {
    final format = switch (image.format.group) {
      ImageFormatGroup.bgra8888 => CameraFrameFormat.bgra8888,
      ImageFormatGroup.jpeg => CameraFrameFormat.jpeg,
      _ => CameraFrameFormat.yuv420,
    };

    return CameraFrameData(
      width: image.width,
      height: image.height,
      format: format,
      sensorOrientation: sensorOrientation,
      planes: image.planes
          .map(
            (p) => CameraPlaneData(
              bytes: Uint8List.fromList(p.bytes),
              bytesPerRow: p.bytesPerRow,
              bytesPerPixel: p.bytesPerPixel,
            ),
          )
          .toList(),
    );
  }

  /// Hentikan stream dan lepas controller kamera tanpa menandai service mati permanen.
  Future<void> disposeController() async {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      if (controller.value.isStreamingImages) {
        try {
          await controller.stopImageStream();
        } catch (_) {}
      }
      await controller.dispose();
    }
  }

  /// Lepas seluruh resource kamera saat halaman ditutup.
  Future<void> dispose() async {
    _isDisposed = true;
    await disposeController();
  }
}
