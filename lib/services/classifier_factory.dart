import '../utils/constants.dart';
import 'classifier_service.dart';
import 'mock_classifier_service.dart';
// import 'tflite_classifier_service.dart'; // Tahap 4

/// Factory untuk memilih classifier berdasarkan flag [kUseMockClassifier].
class ClassifierFactory {
  static ClassifierService create() {
    if (kUseMockClassifier) {
      return MockClassifierService();
    }
    // Tahap 4: return TFLiteClassifierService();
    return MockClassifierService(); // Sementara, sampai TFLite siap
  }
}
