import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'constants.dart';

/// Helper untuk pra-pemrosesan gambar sebelum inferensi.

/// Mengubah [imageBytes] (JPEG/PNG) menjadi input tensor float32
/// dengan ukuran [kModelInputSize] x [kModelInputSize] x 3.
/// Normalisasi: pixel / 255.0 (range 0–1).
Float32List preprocessImage(Uint8List imageBytes) {
  final image = img.decodeImage(imageBytes);
  if (image == null) throw Exception('Gagal decode gambar');

  final resized = img.copyResize(
    image,
    width: kModelInputSize,
    height: kModelInputSize,
    interpolation: img.Interpolation.linear,
  );

  final input = Float32List(kModelInputSize * kModelInputSize * 3);
  int index = 0;
  for (int y = 0; y < kModelInputSize; y++) {
    for (int x = 0; x < kModelInputSize; x++) {
      final pixel = resized.getPixel(x, y);
      input[index++] = pixel.r / 255.0;
      input[index++] = pixel.g / 255.0;
      input[index++] = pixel.b / 255.0;
    }
  }
  return input;
}

/// Menghitung rata-rata brightness gambar (0–255).
/// Digunakan untuk deteksi gambar terlalu gelap.
double calculateBrightness(Uint8List imageBytes) {
  final image = img.decodeImage(imageBytes);
  if (image == null) return 128.0;

  // Sampling kecil untuk performa
  final sampled = img.copyResize(image, width: 64, height: 64);
  double totalBrightness = 0;
  int count = 0;

  for (int y = 0; y < sampled.height; y++) {
    for (int x = 0; x < sampled.width; x++) {
      final pixel = sampled.getPixel(x, y);
      // Luminance formula sederhana
      totalBrightness += (0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b);
      count++;
    }
  }
  return totalBrightness / count;
}

/// Menghitung variance brightness (ukuran ketajaman/blur).
/// Variance rendah → kemungkinan buram.
double calculateBrightnessVariance(Uint8List imageBytes) {
  final image = img.decodeImage(imageBytes);
  if (image == null) return 1000.0;

  final sampled = img.copyResize(image, width: 64, height: 64);
  final values = <double>[];

  for (int y = 0; y < sampled.height; y++) {
    for (int x = 0; x < sampled.width; x++) {
      final pixel = sampled.getPixel(x, y);
      values.add(0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b);
    }
  }

  final mean = values.reduce((a, b) => a + b) / values.length;
  final variance =
      values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
          values.length;
  return variance;
}

// Ambang validasi gambar
const double kMinBrightness = 40.0;   // Di bawah ini → terlalu gelap
const double kMinVariance = 100.0;    // Di bawah ini → kemungkinan buram
