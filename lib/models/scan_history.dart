// Entitas riwayat pemindaian yang disimpan ke database lokal.

class ScanHistory {
  /// ID unik (UUID).
  final String id;

  /// Path file foto yang disimpan.
  final String imagePath;

  /// Label kelas prediksi.
  final String label;

  /// Nama buah (Pisang/Tomat/Jeruk).
  final String fruitName;

  /// Tahap kematangan.
  final String ripeness;

  /// Skor kepercayaan (0.0 – 1.0).
  final double confidence;

  /// Waktu pemindaian.
  final DateTime scannedAt;

  const ScanHistory({
    required this.id,
    required this.imagePath,
    required this.label,
    required this.fruitName,
    required this.ripeness,
    required this.confidence,
    required this.scannedAt,
  });

  /// Konversi ke Map untuk disimpan ke database.
  Map<String, dynamic> toMap() => {
        'id': id,
        'imagePath': imagePath,
        'label': label,
        'fruitName': fruitName,
        'ripeness': ripeness,
        'confidence': confidence,
        'scannedAt': scannedAt.toIso8601String(),
      };

  /// Buat dari Map (hasil query database).
  factory ScanHistory.fromMap(Map<String, dynamic> map) => ScanHistory(
        id: map['id'] as String,
        imagePath: map['imagePath'] as String,
        label: map['label'] as String,
        fruitName: map['fruitName'] as String,
        ripeness: map['ripeness'] as String,
        confidence: (map['confidence'] as num).toDouble(),
        scannedAt: DateTime.parse(map['scannedAt'] as String),
      );
}
