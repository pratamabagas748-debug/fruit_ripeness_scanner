import 'dart:math';
import 'dart:typed_data';
import '../models/prediction_result.dart';
import '../utils/constants.dart';
import 'classifier_service.dart';

/// Mock classifier yang mengembalikan prediksi acak.
/// Digunakan saat file model TFLite belum tersedia.
class MockClassifierService implements ClassifierService {
  bool _initialized = false;
  final _random = Random();

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> initialize() async {
    // Simulasi waktu loading model
    await Future.delayed(const Duration(milliseconds: 400));
    _initialized = true;
  }

  @override
  Future<PredictionResult> classify(Uint8List imageBytes) async {
    if (!_initialized) throw Exception('MockClassifier belum diinisialisasi');
    await Future.delayed(const Duration(milliseconds: 100));
    return _generateRandomResult();
  }

  @override
  Future<PredictionResult> classifyFrame(CameraFrameData frame) async {
    if (!_initialized) throw Exception('MockClassifier belum diinisialisasi');
    await Future.delayed(const Duration(milliseconds: 50));
    return _generateRandomResult();
  }

  PredictionResult _generateRandomResult() {
    final scores = <String, double>{};
    double total = 0;
    for (final label in kClassLabels) {
      final score = _random.nextDouble();
      scores[label] = score;
      total += score;
    }

    for (final label in kClassLabels) {
      scores[label] = scores[label]! / total;
    }

    String bestLabel = kClassLabels.first;
    double bestScore = 0;
    for (final entry in scores.entries) {
      if (entry.value > bestScore) {
        bestLabel = entry.key;
        bestScore = entry.value;
      }
    }

    return PredictionResult(
      label: bestLabel,
      confidence: bestScore,
      allScores: scores,
    );
  }

  @override
  void dispose() {
    _initialized = false;
  }
}
