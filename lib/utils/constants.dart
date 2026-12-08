// Konstanta aplikasi dan parameter model.

// --- Parameter Model TFLite ---
const int kModelInputSize = 224; // Ukuran input model (224x224)
// Parameter normalisasi: (pixel - kInputMean) / kInputStd
// Default [0, 1] -> mean 0.0, std 255.0. Untuk [-1, 1], ubah ke 127.5 & 127.5.
const double kInputMean = 0.0;
const double kInputStd = 255.0;

const double kConfidenceThreshold = 0.6; // Ambang skor kepercayaan minimum
const int kInferenceThrottleMs = 250; // ~4 FPS throttle untuk mode real-time

// --- Path Aset ---
const String kModelPath = 'assets/model/fruit_model.tflite';
const String kLabelsPath = 'assets/model/labels.txt';

// --- Flag Mock ---
/// Ubah ke false jika file model TFLite sudah tersedia di assets/model/.
const bool kUseMockClassifier = true;

// --- Label Kelas (harus sama urutan dengan labels.txt) ---
const List<String> kClassLabels = [
  'banana_unripe',
  'banana_ripe',
  'banana_overripe',
  'tomato_unripe',
  'tomato_ripe',
  'tomato_overripe',
  'orange_unripe',
  'orange_ripe',
  'orange_overripe',
  'not_fruit',
];

// --- Nama Tampilan (Bahasa Indonesia) ---
const Map<String, String> kDisplayNames = {
  'banana_unripe': 'Pisang - Belum Matang',
  'banana_ripe': 'Pisang - Matang',
  'banana_overripe': 'Pisang - Terlalu Matang',
  'tomato_unripe': 'Tomat - Belum Matang',
  'tomato_ripe': 'Tomat - Matang',
  'tomato_overripe': 'Tomat - Terlalu Matang',
  'orange_unripe': 'Jeruk - Belum Matang',
  'orange_ripe': 'Jeruk - Matang',
  'orange_overripe': 'Jeruk - Terlalu Matang',
  'not_fruit': 'Bukan Buah',
};

// --- Nama Buah ---
const Map<String, String> kFruitNames = {
  'banana_unripe': 'Pisang',
  'banana_ripe': 'Pisang',
  'banana_overripe': 'Pisang',
  'tomato_unripe': 'Tomat',
  'tomato_ripe': 'Tomat',
  'tomato_overripe': 'Tomat',
  'orange_unripe': 'Jeruk',
  'orange_ripe': 'Jeruk',
  'orange_overripe': 'Jeruk',
  'not_fruit': '-',
};

// --- Tahap Kematangan ---
const Map<String, String> kRipenessStage = {
  'banana_unripe': 'Belum Matang',
  'banana_ripe': 'Matang',
  'banana_overripe': 'Terlalu Matang',
  'tomato_unripe': 'Belum Matang',
  'tomato_ripe': 'Matang',
  'tomato_overripe': 'Terlalu Matang',
  'orange_unripe': 'Belum Matang',
  'orange_ripe': 'Matang',
  'orange_overripe': 'Terlalu Matang',
  'not_fruit': '-',
};
