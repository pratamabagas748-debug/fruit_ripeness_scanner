import 'dart:typed_data';
import '../models/prediction_result.dart';

/// Data satu plane piksel kamera yang aman dikirim antar-Isolate.
class CameraPlaneData {
  final Uint8List bytes;
  final int bytesPerRow;
  final int? bytesPerPixel;

  const CameraPlaneData({
    required this.bytes,
    required this.bytesPerRow,
    this.bytesPerPixel,
  });
}

/// Format piksel frame kamera.
enum CameraFrameFormat { yuv420, bgra8888, jpeg }

/// Representasi frame kamera real-time yang aman dikirim lewat SendPort.
class CameraFrameData {
  final int width;
  final int height;
  final CameraFrameFormat format;
  final List<CameraPlaneData> planes;
  final int sensorOrientation;

  const CameraFrameData({
    required this.width,
    required this.height,
    required this.format,
    required this.planes,
    this.sensorOrientation = 0,
  });
}

/// Interface abstrak untuk classifier.
/// Diimplementasi oleh MockClassifierService dan TFLiteClassifierService.
abstract class ClassifierService {
  /// Inisialisasi model (muat interpreter, label, dll).
  Future<void> initialize();

  /// Jalankan inferensi pada gambar [imageBytes] (JPEG/PNG).
  Future<PredictionResult> classify(Uint8List imageBytes);

  /// Jalankan inferensi pada frame kamera real-time [frame].
  Future<PredictionResult> classifyFrame(CameraFrameData frame);

  /// Lepas resource (interpreter, isolate).
  void dispose();

  /// Apakah service sudah diinisialisasi.
  bool get isInitialized;
}
