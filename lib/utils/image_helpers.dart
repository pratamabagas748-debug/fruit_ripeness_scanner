import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../services/classifier_service.dart';
import 'constants.dart';

// Helper untuk pra-pemrosesan dan analisis kualitas gambar.

// Ambang validasi gambar
const double kMinBrightness = 40.0; // Di bawah ini → terlalu gelap
const double kMinVariance = 100.0; // Di bawah ini → kemungkinan buram

/// Hasil analisis kualitas gambar (kecerahan & ketajaman sederhana).
class ImageQualityResult {
  final double brightness;
  final double variance;

  const ImageQualityResult({
    required this.brightness,
    required this.variance,
  });

  bool get isTooDark => brightness < kMinBrightness;
  bool get isTooBlurry => variance < kMinVariance;
  bool get hasWarning => isTooDark || isTooBlurry;

  /// Pesan peringatan singkat dalam Bahasa Indonesia, atau null jika gambar baik.
  String? get warningMessage {
    if (isTooDark && isTooBlurry) {
      return 'Gambar terlalu gelap dan tampak buram. Tambah pencahayaan serta tahan kamera agar stabil.';
    }
    if (isTooDark) {
      return 'Gambar terlalu gelap. Coba arahkan ke tempat yang lebih terang.';
    }
    if (isTooBlurry) {
      return 'Gambar tampak buram. Tahan kamera agar stabil dan fokus pada buah.';
    }
    return null;
  }
}

/// Mengubah [imageBytes] (JPEG/PNG) menjadi [img.Image] ukuran [inputSize]x[inputSize].
img.Image decodeAndResizeBytes(
  Uint8List imageBytes, {
  int inputSize = kModelInputSize,
}) {
  final image = img.decodeImage(imageBytes);
  if (image == null) throw Exception('Gagal decode gambar');

  return img.copyResize(
    image,
    width: inputSize,
    height: inputSize,
    interpolation: img.Interpolation.linear,
  );
}

/// Mengonversi [CameraFrameData] menjadi [img.Image] berukuran [inputSize]x[inputSize]
/// sekaligus menyesuaikan orientasi sensor kamera.
img.Image decodeAndResizeCameraFrame(
  CameraFrameData frame, {
  int inputSize = kModelInputSize,
}) {
  late img.Image rgbImage;

  if (frame.format == CameraFrameFormat.jpeg) {
    rgbImage =
        decodeAndResizeBytes(frame.planes.first.bytes, inputSize: inputSize);
  } else if (frame.format == CameraFrameFormat.bgra8888) {
    rgbImage = _resizeBgra8888(frame, inputSize);
  } else {
    rgbImage = _resizeYuv420(frame, inputSize);
  }

  // Putar frame yang sudah kecil agar orientasi tegak sesuai orientasi kamera
  if (frame.sensorOrientation != 0) {
    return img.copyRotate(rgbImage, angle: frame.sensorOrientation);
  }
  return rgbImage;
}

/// Konversi + resize langsung dari BGRA8888 ke ukuran [targetSize].
img.Image _resizeBgra8888(CameraFrameData frame, int targetSize) {
  final plane = frame.planes.first;
  final out = img.Image(width: targetSize, height: targetSize);
  final srcW = frame.width;
  final srcH = frame.height;
  final bytes = plane.bytes;
  final rowStride = plane.bytesPerRow;

  for (int ty = 0; ty < targetSize; ty++) {
    final sy = (ty * srcH) ~/ targetSize;
    final rowOffset = sy * rowStride;
    for (int tx = 0; tx < targetSize; tx++) {
      final sx = (tx * srcW) ~/ targetSize;
      final idx = rowOffset + sx * 4;
      final b = bytes[idx];
      final g = bytes[idx + 1];
      final r = bytes[idx + 2];
      out.setPixelRgb(tx, ty, r, g, b);
    }
  }
  return out;
}

/// Konversi + resize langsung dari YUV420 ke RGB [targetSize]x[targetSize] dalam satu pass.
img.Image _resizeYuv420(CameraFrameData frame, int targetSize) {
  final yPlane = frame.planes[0];
  final hasSeparateUv = frame.planes.length >= 3;
  final uPlane = frame.planes.length >= 2 ? frame.planes[1] : yPlane;
  final vPlane = hasSeparateUv ? frame.planes[2] : uPlane;

  final out = img.Image(width: targetSize, height: targetSize);
  final srcW = frame.width;
  final srcH = frame.height;

  final yRowStride = yPlane.bytesPerRow;
  final uvRowStride = uPlane.bytesPerRow;
  final uvPixelStride = uPlane.bytesPerPixel ?? (hasSeparateUv ? 1 : 2);

  for (int ty = 0; ty < targetSize; ty++) {
    final sy = (ty * srcH) ~/ targetSize;
    final uvRow = (sy >> 1) * uvRowStride;
    final yRow = sy * yRowStride;

    for (int tx = 0; tx < targetSize; tx++) {
      final sx = (tx * srcW) ~/ targetSize;
      final yVal = yPlane.bytes[yRow + sx];

      int uVal = 0;
      int vVal = 0;
      if (frame.planes.length >= 3) {
        final uvIdx = uvRow + (sx >> 1) * uvPixelStride;
        uVal = uPlane.bytes[uvIdx] - 128;
        vVal = vPlane.bytes[uvIdx] - 128;
      } else if (frame.planes.length == 2) {
        // Format NV21 (V lalu U interleaved pada plane kedua)
        final uvIdx = uvRow + (sx >> 1) * 2;
        if (uvIdx + 1 < uPlane.bytes.length) {
          vVal = uPlane.bytes[uvIdx] - 128;
          uVal = uPlane.bytes[uvIdx + 1] - 128;
        }
      }

      final r = (yVal + 1.370705 * vVal).round().clamp(0, 255);
      final g =
          (yVal - 0.337633 * uVal - 0.698001 * vVal).round().clamp(0, 255);
      final b = (yVal + 1.732446 * uVal).round().clamp(0, 255);

      out.setPixelRgb(tx, ty, r, g, b);
    }
  }
  return out;
}

/// Konversi [img.Image] (sudah berukuran [inputSize]) ke Float32List ter-normalisasi.
Float32List imageToFloat32Tensor(
  img.Image resized, {
  int inputSize = kModelInputSize,
  double mean = kInputMean,
  double std = kInputStd,
}) {
  final input = Float32List(inputSize * inputSize * 3);
  int index = 0;
  for (int y = 0; y < inputSize; y++) {
    for (int x = 0; x < inputSize; x++) {
      final pixel = resized.getPixel(x, y);
      input[index++] = (pixel.r - mean) / std;
      input[index++] = (pixel.g - mean) / std;
      input[index++] = (pixel.b - mean) / std;
    }
  }
  return input;
}

/// Konversi [img.Image] (sudah berukuran [inputSize]) ke Uint8List (0–255) untuk model quantized.
Uint8List imageToUint8Tensor(
  img.Image resized, {
  int inputSize = kModelInputSize,
}) {
  final input = Uint8List(inputSize * inputSize * 3);
  int index = 0;
  for (int y = 0; y < inputSize; y++) {
    for (int x = 0; x < inputSize; x++) {
      final pixel = resized.getPixel(x, y);
      input[index++] = pixel.r.toInt();
      input[index++] = pixel.g.toInt();
      input[index++] = pixel.b.toInt();
    }
  }
  return input;
}

/// Mengubah [imageBytes] (JPEG/PNG) menjadi input tensor float32
/// dengan ukuran [kModelInputSize] x [kModelInputSize] x 3.
Float32List preprocessImage(Uint8List imageBytes) {
  final resized = decodeAndResizeBytes(imageBytes);
  return imageToFloat32Tensor(resized);
}

/// Menganalisis kecerahan dan variance gambar [imageBytes] dalam satu kali decode.
ImageQualityResult analyzeImageQuality(Uint8List imageBytes) {
  final image = img.decodeImage(imageBytes);
  if (image == null) {
    return const ImageQualityResult(brightness: 128.0, variance: 1000.0);
  }

  final sampled = img.copyResize(image, width: 64, height: 64);
  final values = <double>[];
  for (int y = 0; y < sampled.height; y++) {
    for (int x = 0; x < sampled.width; x++) {
      final pixel = sampled.getPixel(x, y);
      values.add(0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b);
    }
  }
  return _metricsFromLuminance(values);
}

/// Menganalisis kualitas frame kamera real-time secara cepat melalui sampling 32x32.
ImageQualityResult analyzeCameraFrameQuality(CameraFrameData frame) {
  if (frame.format == CameraFrameFormat.jpeg) {
    return analyzeImageQuality(frame.planes.first.bytes);
  }

  const sampleGrid = 32;
  final values = <double>[];
  final plane = frame.planes.first;
  final bytes = plane.bytes;
  final rowStride = plane.bytesPerRow;

  for (int gy = 0; gy < sampleGrid; gy++) {
    final sy = (gy * frame.height) ~/ sampleGrid;
    final rowOffset = sy * rowStride;
    for (int gx = 0; gx < sampleGrid; gx++) {
      final sx = (gx * frame.width) ~/ sampleGrid;
      if (frame.format == CameraFrameFormat.bgra8888) {
        final idx = rowOffset + sx * 4;
        if (idx + 2 < bytes.length) {
          values.add(0.299 * bytes[idx + 2] +
              0.587 * bytes[idx + 1] +
              0.114 * bytes[idx]);
        }
      } else {
        // Plane Y pada YUV420/NV21 langsung merepresentasikan luminance (0–255)
        final idx = rowOffset + sx;
        if (idx < bytes.length) {
          values.add(bytes[idx].toDouble());
        }
      }
    }
  }

  if (values.isEmpty) {
    return const ImageQualityResult(brightness: 128.0, variance: 1000.0);
  }
  return _metricsFromLuminance(values);
}

ImageQualityResult _metricsFromLuminance(List<double> values) {
  final mean = values.reduce((a, b) => a + b) / values.length;
  final variance =
      values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
          values.length;
  return ImageQualityResult(brightness: mean, variance: variance);
}

/// Menghitung rata-rata brightness gambar (0–255).
double calculateBrightness(Uint8List imageBytes) =>
    analyzeImageQuality(imageBytes).brightness;

/// Menghitung variance brightness (ukuran ketajaman/blur).
double calculateBrightnessVariance(Uint8List imageBytes) =>
    analyzeImageQuality(imageBytes).variance;
