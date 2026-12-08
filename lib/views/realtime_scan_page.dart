import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/prediction_result.dart';
import '../services/camera_service.dart';
import '../utils/advice.dart';
import '../utils/constants.dart';
import '../viewmodels/scan_view_model.dart';
import '../widgets/confidence_bar.dart';
import 'result_page.dart';

/// Halaman pemindaian real-time dengan preview kamera dan hasil prediksi terus-menerus.
class RealtimeScanPage extends StatefulWidget {
  const RealtimeScanPage({super.key});

  @override
  State<RealtimeScanPage> createState() => _RealtimeScanPageState();
}

class _RealtimeScanPageState extends State<RealtimeScanPage>
    with WidgetsBindingObserver {
  final CameraService _cameraService = CameraService();

  bool _isInitializingCamera = true;
  bool _isCapturing = false;
  String? _cameraError;
  late final ScanViewModel _scanViewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanViewModel = context.read<ScanViewModel>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scanViewModel.resetRealtime();
      _startCameraAndStream();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Hentikan stream & lepas kamera saat aplikasi masuk background/inactive
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_cameraService.disposeController());
    } else if (state == AppLifecycleState.resumed && mounted) {
      _startCameraAndStream();
    }
  }

  Future<void> _startCameraAndStream() async {
    if (!mounted) return;
    setState(() {
      _isInitializingCamera = true;
      _cameraError = null;
    });

    try {
      await _cameraService.initialize(resolution: ResolutionPreset.medium);
      if (!mounted) return;

      await _cameraService.startStream((CameraImage image) {
        if (!mounted || _isCapturing) return;
        final frame = CameraService.toFrameData(
          image,
          sensorOrientation: _cameraService.sensorOrientation,
        );
        unawaited(_scanViewModel.processRealtimeFrame(frame));
      });
    } catch (e) {
      if (!mounted) return;
      _cameraError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) {
        setState(() => _isInitializingCamera = false);
      }
    }
  }

  /// Ambil foto dari kamera real-time untuk konfirmasi dan simpan ke riwayat.
  Future<void> _captureAndOpenResult() async {
    if (_isCapturing || !_cameraService.isInitialized) return;

    setState(() => _isCapturing = true);
    try {
      final XFile? file = await _cameraService.takePicture();
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      await _scanViewModel.classifyImage(bytes);
      if (!mounted) return;

      final result = _scanViewModel.result;
      if (result != null) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ResultPage(
              result: result,
              imagePath: file.path,
              imageQuality: _scanViewModel.imageQuality,
            ),
          ),
        );
      }

      if (mounted) {
        await _cameraService.startStream((CameraImage image) {
          if (!mounted || _isCapturing) return;
          final frame = CameraService.toFrameData(
            image,
            sensorOrientation: _cameraService.sensorOrientation,
          );
          unawaited(_scanViewModel.processRealtimeFrame(frame));
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scanViewModel.resetRealtime();
    unawaited(_cameraService.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pindai Real-Time'),
        centerTitle: true,
      ),
      body: Consumer<ScanViewModel>(
        builder: (context, vm, _) {
          if (_isInitializingCamera) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Menyiapkan kamera...'),
                ],
              ),
            );
          }

          if (_cameraError != null || !_cameraService.isInitialized) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off_outlined,
                        size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(
                      _cameraError ?? 'Kamera tidak tersedia.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _startCameraAndStream,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final controller = _cameraService.controller!;
          final qualityWarning = vm.realtimeQuality?.warningMessage;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Preview kamera
              Center(child: CameraPreview(controller)),

              // Panduan area tengah
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.7),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),

              // Peringatan gambar terlalu gelap / buram di bagian atas
              if (qualityWarning != null)
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: _buildQualityBanner(qualityWarning),
                ),

              // Panel hasil prediksi real-time di bawah
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPredictionCard(
                        context,
                        vm.realtimeResult,
                        vm.error,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed:
                              _isCapturing ? null : _captureAndOpenResult,
                          icon: _isCapturing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.camera_alt),
                          label: Text(
                            _isCapturing
                                ? 'Memproses...'
                                : 'Ambil Foto & Simpan',
                          ),
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildQualityBanner(String warning) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.8)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wb_sunny_outlined, color: Colors.amber, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              warning,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPredictionCard(
    BuildContext context,
    PredictionResult? result,
    String? error,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    if (error != null) {
      return Card(
        color: colorScheme.errorContainer.withValues(alpha: 0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            error,
            style: TextStyle(color: colorScheme.onErrorContainer),
          ),
        ),
      );
    }

    if (result == null) {
      return Card(
        color: colorScheme.surface.withValues(alpha: 0.92),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Arahkan kamera ke buah...'),
            ],
          ),
        ),
      );
    }

    if (!result.isValid) {
      return Card(
        color: colorScheme.surface.withValues(alpha: 0.94),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Buah tidak terdeteksi, coba atur posisi/cahaya',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final label = result.label;
    final displayName = kDisplayNames[label] ?? label;
    final advice = kAdvicePerClass[label] ?? '';
    final isOrange = label.startsWith('orange_');
    final percent = (result.confidence * 100).toStringAsFixed(1);

    return Card(
      color: colorScheme.surface.withValues(alpha: 0.94),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    displayName,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  '$percent%',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConfidenceBar(confidence: result.confidence),
            const SizedBox(height: 8),
            Text(advice, style: Theme.of(context).textTheme.bodySmall),
            if (isOrange) ...[
              const SizedBox(height: 4),
              Text(
                kOrangeDisclaimer,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
