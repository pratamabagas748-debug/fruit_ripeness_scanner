import '../models/scan_history.dart';
import 'database_helper.dart';
import 'scan_image_storage.dart';

/// Repository untuk operasi CRUD riwayat pemindaian dan file foto lokal.
class HistoryRepository {
  final DatabaseHelper _dbHelper;
  final ScanImageStorage _imageStorage;

  HistoryRepository({
    DatabaseHelper? dbHelper,
    ScanImageStorage? imageStorage,
  })  : _dbHelper = dbHelper ?? DatabaseHelper(),
        _imageStorage = imageStorage ?? ScanImageStorage();

  /// Simpan hasil pemindaian baru beserta salinan foto permanen.
  Future<ScanHistory> insert(ScanHistory history) async {
    final savedPath =
        await _imageStorage.saveImage(history.imagePath, history.id);
    final persisted = ScanHistory(
      id: history.id,
      imagePath: savedPath,
      label: history.label,
      fruitName: history.fruitName,
      ripeness: history.ripeness,
      confidence: history.confidence,
      scannedAt: history.scannedAt,
    );

    final db = await _dbHelper.database;
    await db.insert('scan_history', persisted.toMap());
    return persisted;
  }

  /// Ambil riwayat dengan filter opsional buah dan tahap kematangan.
  Future<List<ScanHistory>> getFiltered({
    String? fruitName,
    String? ripeness,
  }) async {
    final db = await _dbHelper.database;

    final conditions = <String>[];
    final args = <Object?>[];

    if (fruitName != null) {
      conditions.add('fruitName = ?');
      args.add(fruitName);
    }
    if (ripeness != null) {
      conditions.add('ripeness = ?');
      args.add(ripeness);
    }

    final maps = await db.query(
      'scan_history',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'scannedAt DESC',
    );
    return maps.map((m) => ScanHistory.fromMap(m)).toList();
  }

  /// Ambil semua riwayat, urut dari terbaru.
  Future<List<ScanHistory>> getAll() => getFiltered();

  /// Hapus satu riwayat berdasarkan ID beserta file fotonya.
  Future<void> deleteById(String id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'scan_history',
      columns: ['imagePath'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    await db.delete('scan_history', where: 'id = ?', whereArgs: [id]);

    if (rows.isNotEmpty) {
      await _imageStorage.deleteImage(rows.first['imagePath'] as String);
    }
  }

  /// Hapus semua riwayat beserta seluruh file foto tersimpan.
  Future<void> deleteAll() async {
    final db = await _dbHelper.database;
    await db.delete('scan_history');
    await _imageStorage.deleteAllImages();
  }

  /// Hitung jumlah pindai per kelas (untuk grafik ringkasan).
  Future<Map<String, int>> getCountPerLabel() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT label, COUNT(*) as count FROM scan_history GROUP BY label',
    );
    return {
      for (final row in result)
        row['label'] as String: (row['count'] as num).toInt(),
    };
  }
}
