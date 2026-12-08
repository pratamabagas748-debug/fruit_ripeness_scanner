import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/prediction_result.dart';
import '../models/scan_history.dart';
import '../utils/constants.dart';
import '../viewmodels/history_view_model.dart';
import '../widgets/theme_toggle_button.dart';
import 'result_page.dart';

/// Halaman riwayat pemindaian dengan filter per buah dan per tahap kematangan.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HistoryViewModel>().loadHistories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Consumer<HistoryViewModel>(
      builder: (context, vm, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Riwayat'),
            centerTitle: true,
            actions: [
              if (vm.histories.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.delete_sweep),
                  tooltip: 'Hapus Semua',
                  onPressed: () => _confirmDeleteAll(context, vm),
                ),
              const ThemeToggleButton(),
            ],
          ),
          body: Column(
            children: [
              // Filter bar
              _buildFilterBar(context, vm),

              // Jumlah hasil
              if (vm.histories.isNotEmpty)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${vm.histories.length} hasil ditemukan',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ),

              // Konten
              Expanded(
                child: vm.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.error_outline,
                                      size: 48, color: colorScheme.error),
                                  const SizedBox(height: 12),
                                  Text(vm.error!,
                                      textAlign: TextAlign.center),
                                  const SizedBox(height: 12),
                                  ElevatedButton.icon(
                                    onPressed: vm.loadHistories,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : vm.histories.isEmpty
                            ? _buildEmptyState(context, vm, colorScheme)
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                itemCount: vm.histories.length,
                                itemBuilder: (context, index) {
                                  final h = vm.histories[index];
                                  return _buildHistoryTile(
                                      context, vm, h, colorScheme);
                                },
                              ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    HistoryViewModel vm,
    ColorScheme colorScheme,
  ) {
    final hasActiveFilter =
        vm.filterFruit != null || vm.filterRipeness != null;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            hasActiveFilter ? Icons.filter_list_off : Icons.history,
            size: 64,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            hasActiveFilter
                ? 'Tidak ada riwayat yang cocok'
                : 'Belum ada riwayat',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasActiveFilter
                ? 'Coba ubah atau reset filter'
                : 'Pindai buah lalu simpan hasilnya',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTile(
    BuildContext context,
    HistoryViewModel vm,
    ScanHistory h,
    ColorScheme colorScheme,
  ) {
    final dateStr = DateFormat('dd MMM yyyy, HH:mm').format(h.scannedAt);
    final ripenessColor = _ripenessColor(h.ripeness);

    return Dismissible(
      key: Key(h.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) {
        vm.deleteHistory(h.id);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Riwayat dihapus'),
            duration: Duration(seconds: 2),
          ),
        );
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          onTap: () => _openDetail(context, h),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 56,
              height: 56,
              child: Image.file(
                File(h.imagePath),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.broken_image,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          title: Text(
            kDisplayNames[h.label] ?? h.label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: ripenessColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${(h.confidence * 100).toStringAsFixed(1)}%',
                    style: TextStyle(
                      color: ripenessColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              Text(
                dateStr,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          trailing: Icon(
            Icons.chevron_right,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, ScanHistory h) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResultPage(
          result: PredictionResult(label: h.label, confidence: h.confidence),
          imagePath: h.imagePath,
          isFromHistory: true,
          historyId: h.id,
          scannedAt: h.scannedAt,
        ),
      ),
    );
  }

  Widget _buildFilterBar(BuildContext context, HistoryViewModel vm) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          // Filter buah
          Expanded(
            child: _buildFilterDropdown(
              label: 'Buah',
              value: vm.filterFruit,
              items: const [
                DropdownMenuItem(value: null, child: Text('Semua')),
                DropdownMenuItem(value: 'Pisang', child: Text('Pisang')),
                DropdownMenuItem(value: 'Tomat', child: Text('Tomat')),
                DropdownMenuItem(value: 'Jeruk', child: Text('Jeruk')),
              ],
              onChanged: (v) => vm.setFilterFruit(v),
            ),
          ),
          const SizedBox(width: 8),
          // Filter tahap
          Expanded(
            child: _buildFilterDropdown(
              label: 'Tahap',
              value: vm.filterRipeness,
              items: const [
                DropdownMenuItem(value: null, child: Text('Semua')),
                DropdownMenuItem(
                    value: 'Belum Matang', child: Text('Belum Matang')),
                DropdownMenuItem(value: 'Matang', child: Text('Matang')),
                DropdownMenuItem(
                    value: 'Terlalu Matang', child: Text('Terlalu Matang')),
              ],
              onChanged: (v) => vm.setFilterRipeness(v),
            ),
          ),
          // Tombol reset
          if (vm.filterFruit != null || vm.filterRipeness != null)
            IconButton(
              icon: const Icon(Icons.filter_alt_off),
              tooltip: 'Reset Filter',
              onPressed: vm.clearFilters,
            ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown({
    required String label,
    required String? value,
    required List<DropdownMenuItem<String?>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        isDense: true,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          isDense: true,
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final result = await showDialog<bool>(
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
    return result ?? false;
  }

  void _confirmDeleteAll(BuildContext context, HistoryViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Semua?'),
        content: const Text('Semua riwayat pemindaian akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              vm.deleteAllHistories();
              Navigator.pop(ctx);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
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
}
