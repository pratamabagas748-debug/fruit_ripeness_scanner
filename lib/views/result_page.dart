import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/prediction_result.dart';
import '../utils/advice.dart';
import '../utils/constants.dart';
import '../utils/image_helpers.dart';
import '../viewmodels/history_view_model.dart';
import '../widgets/confidence_bar.dart';

/// Halaman hasil prediksi (juga digunakan untuk melihat detail riwayat).
class ResultPage extends StatefulWidget {
  final PredictionResult result;
  final String imagePath;
  final ImageQualityResult? imageQuality;
  final bool isFromHistory;
  final String? historyId;
  final DateTime? scannedAt;

  const ResultPage({
    super.key,
    required this.result,
    required this.imagePath,
    this.imageQuality,
    this.isFromHistory = false,
    this.historyId,
    this.scannedAt,
  });

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  bool _isSaved = false;
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.result.label;
    final displayName = kDisplayNames[label] ?? label;
    final fruitName = kFruitNames[label] ?? '-';
    final ripeness = kRipenessStage[label] ?? '-';
    final advice = kAdvicePerClass[label] ?? '';
    final confidencePercent =
        (widget.result.confidence * 100).toStringAsFixed(1);
    final isOrange = label.startsWith('orange_');
    final isNotDetected = !widget.result.isValid && !widget.isFromHistory;
    final qualityWarning = widget.imageQuality?.warningMessage;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isFromHistory ? 'Detail Riwayat' : 'Hasil Prediksi'),
        centerTitle: true,
        actions: [
          if (widget.isFromHistory && widget.historyId != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Hapus Riwayat',
              onPressed: () => _confirmAndDelete(context),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Gambar
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                File(widget.imagePath),
                height: 250,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 250,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.broken_image, size: 64),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Peringatan gambar terlalu gelap / buram
            if (qualityWarning != null) ...[
              _buildWarningCard(
                context,
                icon: Icons.wb_sunny_outlined,
                color: isDark ? Colors.amber[300]! : Colors.amber[800]!,
                message: qualityWarning,
              ),
              const SizedBox(height: 12),
            ],

            // Pesan jika tidak terdeteksi atau confidence di bawah ambang
            if (isNotDetected) ...[
              _buildWarningCard(
                context,
                icon: Icons.warning_amber_rounded,
                color: isDark ? Colors.orange[300]! : Colors.orange[800]!,
                message: 'Buah tidak terdeteksi, coba atur posisi/cahaya',
              ),
              const SizedBox(height: 16),
              _buildActionButton(
                context,
                icon: Icons.refresh,
                label: 'Pindai Lagi',
                onPressed: () => Navigator.pop(context),
              ),
            ],

            if (!isNotDetected) ...[
              // Card hasil utama
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _ripenessColor(ripeness)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              _ripenessIcon(ripeness),
                              color: _ripenessColor(ripeness),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    _buildChip(
                                        fruitName, Icons.eco, Colors.green),
                                    const SizedBox(width: 6),
                                    _buildChip(ripeness, Icons.timelapse,
                                        _ripenessColor(ripeness)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      if (widget.scannedAt != null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.access_time,
                                size: 16,
                                color: colorScheme.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Text(
                              DateFormat('dd MMM yyyy, HH:mm')
                                  .format(widget.scannedAt!),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                      color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ],

                      const Divider(height: 28),

                      Text(
                        'Skor Kepercayaan',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 10),
                      ConfidenceBar(confidence: widget.result.confidence),
                      const SizedBox(height: 6),
                      Text(
                        '$confidencePercent%',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.primary,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Card saran
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lightbulb_outline,
                              color: colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Saran',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(advice,
                          style: Theme.of(context).textTheme.bodyMedium),
                      if (isOrange) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 16,
                                color: isDark
                                    ? Colors.blue[200]
                                    : Colors.blue[800],
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  kOrangeDisclaimer,
                                  style: TextStyle(
                                    fontStyle: FontStyle.italic,
                                    color: isDark
                                        ? Colors.blue[200]
                                        : Colors.blue[800],
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              if (!widget.isFromHistory) ...[
                const SizedBox(height: 24),

                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: (_isSaved || _isSaving)
                              ? null
                              : () => _saveToHistory(context),
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(_isSaved ? Icons.check : Icons.save),
                          label: Text(_isSaved ? 'Tersimpan' : 'Simpan'),
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Pindai Lagi'),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWarningCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildChip(String text, IconData icon, Color color) {
    return Chip(
      avatar: Icon(icon, size: 14, color: color),
      label: Text(text, style: TextStyle(fontSize: 11, color: color)),
      backgroundColor: color.withValues(alpha: 0.12),
      side: BorderSide.none,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }

  Color _ripenessColor(String ripeness) {
    switch (ripeness) {
      case 'Belum Matang':
        return Colors.orange;
      case 'Matang':
        return Colors.green;
      case 'Terlalu Matang':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _ripenessIcon(String ripeness) {
    switch (ripeness) {
      case 'Belum Matang':
        return Icons.hourglass_top;
      case 'Matang':
        return Icons.check_circle;
      case 'Terlalu Matang':
        return Icons.warning;
      default:
        return Icons.help_outline;
    }
  }

  Future<void> _saveToHistory(BuildContext context) async {
    setState(() => _isSaving = true);

    final historyVm = context.read<HistoryViewModel>();
    final success = await historyVm.saveScanResult(
      result: widget.result,
      sourceImagePath: widget.imagePath,
    );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (success) _isSaved = true;
    });

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Tersimpan ke riwayat!'
              : (historyVm.error ?? 'Gagal menyimpan riwayat'),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _confirmAndDelete(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Riwayat?'),
        content: const Text('Riwayat ini akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true || !context.mounted) return;
    await context.read<HistoryViewModel>().deleteHistory(widget.historyId!);
    if (!context.mounted) return;
    Navigator.pop(context);
  }
}
