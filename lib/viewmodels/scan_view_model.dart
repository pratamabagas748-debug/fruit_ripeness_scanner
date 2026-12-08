import 'dart:isolate';
import 'package:flutter/foundation.dart';
import '../models/prediction_result.dart';
import '../services/classifier_factory.dart';
import '../services/classifier_service.dart';
import '../utils/constants.dart';
import '../utils/image_helpers.dart';

/// ViewModel untuk halaman scan (mode foto maupun real-time).
/// Mengelola state prediksi, validasi kualitas gambar, throttling, dan classifier.
class ScanViewModel extends ChangeNotifier {
  final ClassifierService _classifier;
  final int _throttleMs;

  PredictionResult? _result;
  PredictionResult? _realtimeResult;
  ImageQualityResult? _imageQuality;
  ImageQualityResult? _realtimeQuality;
  bool _isLoading = false;
  bool _isProcessingFrame = false;
  String? _error;
  DateTime? _lastInferenceAt;

  PredictionResult? get result => _result;
  PredictionResult? get realtimeResult => _realtimeResult;
  ImageQualityResult? get imageQuality => _imageQuality;
  ImageQualityResult? get realtimeQuality => _realtimeQuality;
  bool get isLoading => _isLoading;
  bool get isProcessingFrame => _isProcessingFrame;
  String? get error => _error;
  bool get isClassifierReady => _classifier.isInitialized;

  ScanViewModel({
    ClassifierService? classifier,
    int throttleMs = kInferenceThrottleMs,
  })  : _classifier = classifier ?? ClassifierFactory.create(),
        _throttleMs = throttleMs;

  /// Inisialisasi classifier (dimuat sekali saat halaman dibuka).
  Future<void> initClassifier() async {
    if (_classifier.isInitialized) return;
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _classifier.initialize();
    } catch (e) {
      _error = 'Gagal memuat model: ${e.toString().replaceFirst('Exception: ', '')}';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Jalankan klasifikasi dan pengecekan kualitas gambar (gelap/buram) untuk mode foto.
  Future<void> classifyImage(Uint8List imageBytes) async {
    if (!_classifier.isInitialized) {
      _error = 'Classifier belum siap';
      notifyListeners();
      return;
    }

    try {
      _isLoading = true;
      _error = null;
      _imageQuality = null;
      notifyListeners();

      final results = await Future.wait([
        _classifier.classify(imageBytes),
        Isolate.run(() => analyzeImageQuality(imageBytes)),
      ]);

      _result = results[0] as PredictionResult;
      _imageQuality = results[1] as ImageQualityResult;
    } catch (e) {
      _error = 'Gagal melakukan prediksi: ${e.toString().replaceFirst('Exception: ', '')}';
      _result = null;
      _imageQuality = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Proses frame kamera real-time dengan throttling ~3–5 FPS ([kInferenceThrottleMs])
  /// serta pengecekan kecerahan & ketajaman frame.
  Future<void> processRealtimeFrame(CameraFrameData frame) async {
    if (!_classifier.isInitialized || _isProcessingFrame) return;

    final now = DateTime.now();
    if (_lastInferenceAt != null &&
        now.difference(_lastInferenceAt!).inMilliseconds < _throttleMs) {
      return;
    }

    _isProcessingFrame = true;
    _lastInferenceAt = now;

    try {
      _realtimeQuality = analyzeCameraFrameQuality(frame);
      final prediction = await _classifier.classifyFrame(frame);
      _realtimeResult = prediction;
      _error = null;
    } catch (e) {
      _error = 'Gagal memproses frame: $e';
    } finally {
      _isProcessingFrame = false;
      notifyListeners();
    }
  }

  /// Bersihkan hasil prediksi mode real-time saat sesi dihentikan.
  void resetRealtime() {
    _realtimeResult = null;
    _realtimeQuality = null;
    _isProcessingFrame = false;
    _lastInferenceAt = null;
    notifyListeners();
  }

  /// Bersihkan hasil prediksi mode foto.
  void clearResult() {
    _result = null;
    _imageQuality = null;
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _classifier.dispose();
    super.dispose();
  }
}
