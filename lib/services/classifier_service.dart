import 'dart:typed_data';
import '../models/prediction_result.dart';

/// Interface abstrak untuk classifier.
/// Diimplementasi oleh MockClassifierService dan (nanti) TFLite ClassifierService.
abstract class ClassifierService {
  /// Inisialisasi model (muat interpreter, label, dll).
  Future<void> initialize();

  /// Jalankan inferensi pada gambar [imageBytes] (JPEG/PNG).
  /// Mengembalikan [PredictionResult].
  Future<PredictionResult> classify(Uint8List imageBytes);

  /// Lepas resource (interpreter, isolate).
  void dispose();

  /// Apakah service sudah diinisialisasi.
  bool get isInitialized;
}
