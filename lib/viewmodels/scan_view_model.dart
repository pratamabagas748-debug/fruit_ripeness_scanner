import 'package:flutter/foundation.dart';
import '../models/prediction_result.dart';
import '../services/classifier_service.dart';
import '../services/classifier_factory.dart';

/// ViewModel untuk halaman scan.
/// Mengelola state prediksi dan interaksi dengan classifier.
class ScanViewModel extends ChangeNotifier {
  final ClassifierService _classifier;

  PredictionResult? _result;
  bool _isLoading = false;
  String? _error;

  PredictionResult? get result => _result;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isClassifierReady => _classifier.isInitialized;

  ScanViewModel({ClassifierService? classifier})
      : _classifier = classifier ?? ClassifierFactory.create();

  /// Inisialisasi classifier (panggil sekali saat halaman dibuka).
  Future<void> initClassifier() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _classifier.initialize();
    } catch (e) {
      _error = 'Gagal memuat model: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Jalankan klasifikasi pada gambar [imageBytes].
  Future<void> classifyImage(Uint8List imageBytes) async {
    if (!_classifier.isInitialized) {
      _error = 'Classifier belum siap';
      notifyListeners();
      return;
    }

    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _result = await _classifier.classify(imageBytes);
    } catch (e) {
      _error = 'Gagal melakukan prediksi: $e';
      _result = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Bersihkan hasil prediksi.
  void clearResult() {
    _result = null;
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _classifier.dispose();
    super.dispose();
  }
}
