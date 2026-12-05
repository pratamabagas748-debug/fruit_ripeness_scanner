import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../data/history_repository.dart';
import '../models/prediction_result.dart';
import '../models/scan_history.dart';
import '../utils/constants.dart';

/// ViewModel untuk halaman riwayat pemindaian.
class HistoryViewModel extends ChangeNotifier {
  final HistoryRepository _repository;
  final Uuid _uuid;

  List<ScanHistory> _histories = [];
  bool _isLoading = false;
  String? _error;

  // Filter aktif
  String? _filterFruit;
  String? _filterRipeness;

  List<ScanHistory> get histories => _histories;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get filterFruit => _filterFruit;
  String? get filterRipeness => _filterRipeness;

  HistoryViewModel({
    HistoryRepository? repository,
    Uuid? uuid,
  })  : _repository = repository ?? HistoryRepository(),
        _uuid = uuid ?? const Uuid();

  /// Muat riwayat dari database dengan filter aktif.
  Future<void> loadHistories() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _histories = await _repository.getFiltered(
        fruitName: _filterFruit,
        ripeness: _filterRipeness,
      );
    } catch (e) {
      _error = 'Gagal memuat riwayat: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Simpan hasil prediksi yang dikonfirmasi pengguna ke database lokal.
  Future<bool> saveScanResult({
    required PredictionResult result,
    required String sourceImagePath,
  }) async {
    final label = result.label;
    final history = ScanHistory(
      id: _uuid.v4(),
      imagePath: sourceImagePath,
      label: label,
      fruitName: kFruitNames[label] ?? '-',
      ripeness: kRipenessStage[label] ?? '-',
      confidence: result.confidence,
      scannedAt: DateTime.now(),
    );
    return saveHistory(history);
  }

  /// Simpan entitas riwayat ke database.
  Future<bool> saveHistory(ScanHistory history) async {
    try {
      _error = null;
      await _repository.insert(history);
      await loadHistories();
      return true;
    } catch (e) {
      _error = 'Gagal menyimpan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Set filter buah lalu muat ulang data.
  Future<void> setFilterFruit(String? fruit) async {
    if (_filterFruit == fruit) return;
    _filterFruit = fruit;
    await loadHistories();
  }

  /// Set filter tahap kematangan lalu muat ulang data.
  Future<void> setFilterRipeness(String? ripeness) async {
    if (_filterRipeness == ripeness) return;
    _filterRipeness = ripeness;
    await loadHistories();
  }

  /// Reset semua filter.
  Future<void> clearFilters() async {
    if (_filterFruit == null && _filterRipeness == null) return;
    _filterFruit = null;
    _filterRipeness = null;
    await loadHistories();
  }

  /// Hapus satu riwayat berdasarkan ID.
  Future<void> deleteHistory(String id) async {
    try {
      _error = null;
      await _repository.deleteById(id);
      await loadHistories();
    } catch (e) {
      _error = 'Gagal menghapus: $e';
      notifyListeners();
    }
  }

  /// Hapus semua riwayat.
  Future<void> deleteAllHistories() async {
    try {
      _error = null;
      await _repository.deleteAll();
      await loadHistories();
    } catch (e) {
      _error = 'Gagal menghapus semua: $e';
      notifyListeners();
    }
  }
}
