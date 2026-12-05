import 'package:flutter/foundation.dart';
import '../data/history_repository.dart';
import '../utils/constants.dart';

/// ViewModel untuk halaman ringkasan (grafik jumlah pindai per kelas).
class SummaryViewModel extends ChangeNotifier {
  final HistoryRepository _repository;

  Map<String, int> _countPerLabel = {};
  bool _isLoading = false;
  String? _error;

  Map<String, int> get countPerLabel => _countPerLabel;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Total semua scan tersimpan.
  int get totalScans => _countPerLabel.values.fold(0, (a, b) => a + b);

  SummaryViewModel({HistoryRepository? repository})
      : _repository = repository ?? HistoryRepository();

  /// Muat data ringkasan dari database dan urutkan sesuai urutan kelas model.
  Future<void> loadSummary() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final rawCounts = await _repository.getCountPerLabel();
      final ordered = <String, int>{};

      for (final label in kClassLabels) {
        final count = rawCounts[label];
        if (count != null && count > 0) {
          ordered[label] = count;
        }
      }
      // Sertakan label lain jika ada data di luar kClassLabels
      for (final entry in rawCounts.entries) {
        if (!ordered.containsKey(entry.key) && entry.value > 0) {
          ordered[entry.key] = entry.value;
        }
      }

      _countPerLabel = ordered;
    } catch (e) {
      _error = 'Gagal memuat ringkasan: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
