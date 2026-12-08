import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:fruit_ripeness_scanner/models/prediction_result.dart';
import 'package:fruit_ripeness_scanner/services/classifier_service.dart';
import 'package:fruit_ripeness_scanner/services/mock_classifier_service.dart';
import 'package:fruit_ripeness_scanner/services/tflite_classifier_service.dart';
import 'package:fruit_ripeness_scanner/utils/constants.dart';
import 'package:fruit_ripeness_scanner/utils/image_helpers.dart';
import 'package:fruit_ripeness_scanner/viewmodels/scan_view_model.dart';
import 'package:image/image.dart' as img;

/// Classifier palsu untuk menguji throttling & concurrent frame dropping di ScanViewModel.
class _SlowStubClassifier implements ClassifierService {
  int classifyFrameCount = 0;
  Completer<PredictionResult>? pendingCompleter;
  bool _initialized = false;

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  Future<PredictionResult> classify(Uint8List imageBytes) async {
    return const PredictionResult(label: 'banana_ripe', confidence: 0.9);
  }

  @override
  Future<PredictionResult> classifyFrame(CameraFrameData frame) async {
    classifyFrameCount++;
    if (pendingCompleter != null) {
      return pendingCompleter!.future;
    }
    return const PredictionResult(label: 'tomato_ripe', confidence: 0.85);
  }

  @override
  void dispose() {
    _initialized = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  CameraFrameData buildDummyBgraFrame({int width = 8, int height = 8}) {
    final bytes = Uint8List(width * height * 4);
    for (int i = 0; i < bytes.length; i += 4) {
      bytes[i] = 50; // B
      bytes[i + 1] = 200; // G
      bytes[i + 2] = 255; // R
      bytes[i + 3] = 255; // A
    }
    return CameraFrameData(
      width: width,
      height: height,
      format: CameraFrameFormat.bgra8888,
      planes: [CameraPlaneData(bytes: bytes, bytesPerRow: width * 4)],
      sensorOrientation: 90,
    );
  }

  group('Stage 4: Preprocessing, Mock & TFLite Classifier', () {
    test('preprocessImage menghasilkan tensor ukuran 224x224x3 ter-normalisasi',
        () {
      final image = img.Image(width: 10, height: 10);
      img.fill(image, color: img.ColorRgb8(255, 0, 128));
      final pngBytes = Uint8List.fromList(img.encodePng(image));

      final tensor = preprocessImage(pngBytes);
      expect(tensor.length, kModelInputSize * kModelInputSize * 3);
      expect(tensor[0], closeTo(1.0, 0.01));
      expect(tensor[1], closeTo(0.0, 0.01));
      expect(tensor[2], closeTo(128 / 255.0, 0.01));
    });

    test('decodeAndResizeCameraFrame mengonversi frame BGRA8888 ke ukuran input',
        () {
      final frame = buildDummyBgraFrame(width: 16, height: 12);
      final decoded = decodeAndResizeCameraFrame(frame, inputSize: 32);

      expect(decoded.width, 32);
      expect(decoded.height, 32);
      final pixel = decoded.getPixel(0, 0);
      expect(pixel.r, 255);
      expect(pixel.g, 200);
      expect(pixel.b, 50);
    });

    test('MockClassifierService.classifyFrame mengembalikan label valid',
        () async {
      final service = MockClassifierService();
      await service.initialize();

      final result = await service.classifyFrame(buildDummyBgraFrame());
      expect(kClassLabels.contains(result.label), isTrue);
      expect(result.confidence, inInclusiveRange(0.0, 1.0));

      service.dispose();
      expect(service.isInitialized, isFalse);
    });

    test('TFLiteClassifierService memberi error jelas jika model belum ada',
        () async {
      final service = TFLiteClassifierService();
      await expectLater(
        service.initialize(),
        throwsA(
          predicate((e) => e.toString().contains('Model TFLite tidak ditemukan')),
        ),
      );
      service.dispose();
    });

    test('ScanViewModel menerapkan throttling dan mengabaikan frame saat sibuk',
        () async {
      final stub = _SlowStubClassifier();
      final vm = ScanViewModel(classifier: stub, throttleMs: 250);
      await vm.initClassifier();

      final frame = buildDummyBgraFrame();

      // Simulasikan frame pertama sedang diproses
      stub.pendingCompleter = Completer<PredictionResult>();
      final firstCall = vm.processRealtimeFrame(frame);

      // Frame kedua datang saat masih sibuk -> harus diabaikan
      await vm.processRealtimeFrame(frame);
      expect(stub.classifyFrameCount, 1);

      stub.pendingCompleter!.complete(
        const PredictionResult(label: 'orange_ripe', confidence: 0.92),
      );
      await firstCall;
      expect(vm.realtimeResult?.label, 'orange_ripe');

      // Frame ketiga datang langsung (< 250ms) -> harus ter-throttle
      stub.pendingCompleter = null;
      await vm.processRealtimeFrame(frame);
      expect(stub.classifyFrameCount, 1);

      // Setelah jeda > 250ms -> diproses lagi
      await Future.delayed(const Duration(milliseconds: 270));
      await vm.processRealtimeFrame(frame);
      expect(stub.classifyFrameCount, 2);
      expect(vm.realtimeResult?.label, 'tomato_ripe');

      vm.dispose();
    });
  });
}
