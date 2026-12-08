import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../utils/constants.dart';
import '../utils/permission_helper.dart';
import '../viewmodels/scan_view_model.dart';
import '../widgets/scan_option_card.dart';
import '../widgets/theme_toggle_button.dart';
import 'realtime_scan_page.dart';
import 'result_page.dart';

/// Halaman utama scan: pilihan mode real-time, ambil foto, atau galeri.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final ImagePicker _picker = ImagePicker();
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ScanViewModel>().initClassifier();
    });
  }

  /// Buka halaman scan real-time setelah cek izin kamera.
  Future<void> _openRealtimeScan() async {
    final hasPermission =
        await PermissionHelper.requestCameraPermission(context);
    if (!hasPermission || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RealtimeScanPage()),
    );
  }

  /// Ambil gambar dari kamera dengan pengecekan izin.
  Future<void> _captureFromCamera() async {
    final hasPermission =
        await PermissionHelper.requestCameraPermission(context);
    if (!hasPermission) return;
    await _pickAndClassify(ImageSource.camera);
  }

  /// Ambil gambar dari galeri.
  Future<void> _pickFromGallery() async {
    await _pickAndClassify(ImageSource.gallery);
  }

  /// Ambil gambar lalu jalankan klasifikasi & pengecekan kualitas.
  Future<void> _pickAndClassify(ImageSource source) async {
    final viewModel = context.read<ScanViewModel>();

    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image == null) return;

      if (!mounted) return;
      setState(() => _isProcessing = true);

      final bytes = await image.readAsBytes();
      await viewModel.classifyImage(bytes);

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (viewModel.error != null) {
        _showErrorSnackBar(viewModel.error!);
        return;
      }

      final result = viewModel.result;
      if (result != null && mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ResultPage(
              result: result,
              imagePath: image.path,
              imageQuality: viewModel.imageQuality,
            ),
          ),
        );
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      final msg = switch (e.code) {
        'camera_access_denied' => 'Akses kamera ditolak oleh sistem.',
        'photo_access_denied' => 'Akses galeri foto ditolak oleh sistem.',
        _ => 'Kamera/galeri tidak tersedia (${e.message ?? e.code}).',
      };
      _showErrorSnackBar(msg);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showErrorSnackBar('Gagal memproses gambar: $e');
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mockBannerTextColor = isDark ? Colors.amber[300] : Colors.amber[900];

    return Consumer<ScanViewModel>(
      builder: (context, vm, _) {
        final canScan = vm.isClassifierReady && !_isProcessing;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Pindai Buah'),
            centerTitle: true,
            actions: const [ThemeToggleButton()],
          ),
          body: Stack(
            children: [
              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 16),

                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer
                              .withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.document_scanner_outlined,
                          size: 72,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Fruit Ripeness Scanner',
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pindai buah (pisang, tomat, jeruk) untuk\nmenilai tingkat kematangannya secara offline.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 32),

                      // Status loading model
                      if (vm.isLoading && !_isProcessing)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Text('Memuat model...'),
                            ],
                          ),
                        ),

                      // Error gagal memuat model + tombol coba lagi
                      if (vm.error != null && !_isProcessing)
                        Container(
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.error_outline,
                                      color: colorScheme.onErrorContainer),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      vm.error!,
                                      style: TextStyle(
                                          color: colorScheme.onErrorContainer),
                                    ),
                                  ),
                                ],
                              ),
                              if (!vm.isClassifierReady) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: vm.initClassifier,
                                    icon: const Icon(Icons.refresh, size: 18),
                                    label: const Text('Coba Muat Ulang'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                      // Opsi 1: Mode Real-Time
                      ScanOptionCard(
                        icon: Icons.videocam_rounded,
                        title: 'Pindai Real-Time',
                        subtitle: 'Deteksi langsung melalui kamera (~4 FPS)',
                        onTap: canScan ? _openRealtimeScan : null,
                      ),
                      const SizedBox(height: 12),

                      // Opsi 2: Ambil Foto
                      ScanOptionCard(
                        icon: Icons.camera_alt_rounded,
                        title: 'Ambil Foto',
                        subtitle: 'Ambil satu foto lalu lihat hasil',
                        onTap: canScan ? _captureFromCamera : null,
                      ),
                      const SizedBox(height: 12),

                      // Opsi 3: Galeri
                      ScanOptionCard(
                        icon: Icons.photo_library_rounded,
                        title: 'Pilih dari Galeri',
                        subtitle: 'Pilih foto buah yang sudah ada',
                        onTap: canScan ? _pickFromGallery : null,
                      ),

                      const SizedBox(height: 24),

                      // Info mode mock
                      if (kUseMockClassifier)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.amber.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.science_outlined,
                                  color: mockBannerTextColor, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Mode Mock aktif — hasil prediksi acak.\n'
                                  'Ganti kUseMockClassifier ke false saat model siap.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: mockBannerTextColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              if (_isProcessing)
                Container(
                  color: Colors.black54,
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 16),
                        Text(
                          'Menganalisis gambar...',
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
