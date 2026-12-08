import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fruit_ripeness_scanner/models/prediction_result.dart';
import 'package:fruit_ripeness_scanner/services/classifier_service.dart';
import 'package:fruit_ripeness_scanner/utils/advice.dart';
import 'package:fruit_ripeness_scanner/utils/image_helpers.dart';
import 'package:fruit_ripeness_scanner/viewmodels/scan_view_model.dart';
import 'package:fruit_ripeness_scanner/viewmodels/theme_view_model.dart';
import 'package:fruit_ripeness_scanner/views/result_page.dart';
import 'package:fruit_ripeness_scanner/views/scan_page.dart';
import 'package:fruit_ripeness_scanner/widgets/theme_toggle_button.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';

class _FailingClassifier implements ClassifierService {
  @override
  bool get isInitialized => false;

  @override
  Future<void> initialize() async {
    throw Exception('Model rusak');
  }

  @override
  Future<PredictionResult> classify(Uint8List imageBytes) async {
    throw UnimplementedError();
  }

  @override
  Future<PredictionResult> classifyFrame(CameraFrameData frame) async {
    throw UnimplementedError();
  }

  @override
  void dispose() {}
}

void main() {
  group('Stage 5: Validasi Ambang & Kualitas Gambar', () {
    test('PredictionResult.isValid memeriksa ambang 0.6 dan not_fruit', () {
      expect(
        const PredictionResult(label: 'banana_ripe', confidence: 0.6).isValid,
        isTrue,
      );
      expect(
        const PredictionResult(label: 'banana_ripe', confidence: 0.59).isValid,
        isFalse,
      );
      expect(
        const PredictionResult(label: 'not_fruit', confidence: 0.99).isValid,
        isFalse,
      );
    });

    test('analyzeImageQuality mendeteksi gambar terlalu gelap dan buram', () {
      // Gambar gelap homogen (pixel = 10)
      final darkImg = img.Image(width: 64, height: 64);
      img.fill(darkImg, color: img.ColorRgb8(10, 10, 10));
      final darkQuality =
          analyzeImageQuality(Uint8List.fromList(img.encodePng(darkImg)));
      expect(darkQuality.isTooDark, isTrue);
      expect(darkQuality.isTooBlurry, isTrue);
      expect(darkQuality.warningMessage, isNotNull);

      // Gambar terang tapi flat/buram (pixel = 150 seragam)
      final flatImg = img.Image(width: 64, height: 64);
      img.fill(flatImg, color: img.ColorRgb8(150, 150, 150));
      final flatQuality =
          analyzeImageQuality(Uint8List.fromList(img.encodePng(flatImg)));
      expect(flatQuality.isTooDark, isFalse);
      expect(flatQuality.isTooBlurry, isTrue);

      // Gambar terang & tajam (pola kontras hitam-putih)
      final sharpImg = img.Image(width: 64, height: 64);
      for (int y = 0; y < 64; y++) {
        for (int x = 0; x < 64; x++) {
          final c = ((x + y) % 2 == 0) ? 240 : 40;
          sharpImg.setPixelRgb(x, y, c, c, c);
        }
      }
      final sharpQuality =
          analyzeImageQuality(Uint8List.fromList(img.encodePng(sharpImg)));
      expect(sharpQuality.isTooDark, isFalse);
      expect(sharpQuality.isTooBlurry, isFalse);
      expect(sharpQuality.warningMessage, isNull);
    });

    test('analyzeCameraFrameQuality mendeteksi frame YUV420 gelap', () {
      final yBytes = Uint8List.fromList(List.filled(64 * 64, 15));
      final frame = CameraFrameData(
        width: 64,
        height: 64,
        format: CameraFrameFormat.yuv420,
        planes: [CameraPlaneData(bytes: yBytes, bytesPerRow: 64)],
      );

      final quality = analyzeCameraFrameQuality(frame);
      expect(quality.isTooDark, isTrue);
      expect(quality.hasWarning, isTrue);
    });
  });

  group('Stage 5: UI Validation, Error Handling & Tema', () {
    testWidgets('ResultPage tampilkan pesan tidak terdeteksi dan peringatan gelap',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ResultPage(
            result: PredictionResult(label: 'banana_ripe', confidence: 0.45),
            imagePath: '/nonexistent.jpg',
            imageQuality: ImageQualityResult(brightness: 20, variance: 500),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Buah tidak terdeteksi, coba atur posisi/cahaya'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gambar terlalu gelap'),
        findsOneWidget,
      );
    });

    testWidgets('ResultPage tampilkan disclaimer khusus untuk jeruk',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ResultPage(
            result: PredictionResult(label: 'orange_ripe', confidence: 0.88),
            imagePath: '/nonexistent.jpg',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jeruk - Matang'), findsOneWidget);
      expect(find.text(kOrangeDisclaimer), findsOneWidget);
    });

    testWidgets('ScanPage tampilkan tombol muat ulang saat model gagal dimuat',
        (tester) async {
      final scanVm = ScanViewModel(classifier: _FailingClassifier());
      final themeVm = ThemeViewModel();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: scanVm),
            ChangeNotifierProvider.value(value: themeVm),
          ],
          child: const MaterialApp(home: ScanPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Gagal memuat model'), findsOneWidget);
      expect(find.text('Coba Muat Ulang'), findsOneWidget);
    });

    testWidgets('ThemeToggleButton beralih antara tema terang dan gelap',
        (tester) async {
      final themeVm = ThemeViewModel();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: themeVm,
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(actions: const [ThemeToggleButton()]),
            ),
          ),
        ),
      );

      expect(themeVm.isDark, isFalse);
      await tester.tap(find.byType(ThemeToggleButton));
      await tester.pump();
      expect(themeVm.isDark, isTrue);
    });
  });
}
