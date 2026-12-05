import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../viewmodels/scan_view_model.dart';
import '../utils/constants.dart';
import '../utils/permission_helper.dart';
import '../widgets/scan_option_card.dart';
import 'result_page.dart';

/// Halaman utama scan: mode foto (ambil foto/galeri).
/// Mode real-time akan ditambahkan di Tahap 4.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final ImagePicker _picker = ImagePicker();
  bool _isProcessing = false; // Loading overlay saat klasifikasi

  @override
  void initState() {
    super.initState();
    // Inisialisasi classifier saat halaman dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ScanViewModel>().initClassifier();
    });
  }

  /// Ambil gambar dari kamera, dengan pengecekan izin.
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

  /// Ambil gambar lalu klasifikasi.
  Future<void> _pickAndClassify(ImageSource source) async {
    final viewModel = context.read<ScanViewModel>();

    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image == null) return; // User membatalkan

      if (!mounted) return;
      setState(() => _isProcessing = true);

      final bytes = await image.readAsBytes();
      await viewModel.classifyImage(bytes);

      if (!mounted) return;
      setState(() => _isProcessing = false);

      // Tampilkan error jika ada
      if (viewModel.error != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(viewModel.error!),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final result = viewModel.result;
      if (result != null) {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ResultPage(
              result: result,
              imagePath: image.path,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Consumer<ScanViewModel>(
      builder: (context, vm, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Pindai Buah'),
            centerTitle: true,
          ),
          body: Stack(
            children: [
              // Konten utama
              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 24),

                      // Ikon & judul
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(alpha: 0.3),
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
                        'Pindai buah (pisang, tomat, jeruk) untuk\nmenilai tingkat kematangannya.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 40),

                      // Status classifier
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

                      if (vm.error != null && !_isProcessing)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline,
                                  color: colorScheme.error),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  vm.error!,
                                  style: TextStyle(color: colorScheme.error),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Kartu opsi scan
                      ScanOptionCard(
                        icon: Icons.camera_alt_rounded,
                        title: 'Ambil Foto',
                        subtitle: 'Gunakan kamera untuk memindai buah',
                        onTap: vm.isClassifierReady && !_isProcessing
                            ? _captureFromCamera
                            : null,
                      ),
                      const SizedBox(height: 12),
                      ScanOptionCard(
                        icon: Icons.photo_library_rounded,
                        title: 'Pilih dari Galeri',
                        subtitle: 'Pilih foto buah yang sudah ada',
                        onTap: vm.isClassifierReady && !_isProcessing
                            ? _pickFromGallery
                            : null,
                      ),

                      const SizedBox(height: 24),

                      // Info mode mock
                      if (kUseMockClassifier)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.amber.withValues(alpha: 0.3)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.science_outlined,
                                  color: Colors.amber, size: 20),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Mode Mock aktif — hasil prediksi acak.\n'
                                  'Ganti kUseMockClassifier ke false saat model siap.',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.amber),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Loading overlay saat klasifikasi berjalan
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
