// Model hasil prediksi dari classifier.

class PredictionResult {
  /// Label kelas prediksi (misal: 'banana_ripe').
  final String label;

  /// Skor kepercayaan (0.0 – 1.0).
  final double confidence;

  /// Semua skor per kelas (opsional, untuk debug/detail).
  final Map<String, double>? allScores;

  const PredictionResult({
    required this.label,
    required this.confidence,
    this.allScores,
  });

  /// Apakah prediksi ini valid (di atas ambang dan bukan not_fruit).
  bool get isValid =>
      label != 'not_fruit' && confidence >= 0.6;

  @override
  String toString() => 'PredictionResult($label, ${(confidence * 100).toStringAsFixed(1)}%)';
}
