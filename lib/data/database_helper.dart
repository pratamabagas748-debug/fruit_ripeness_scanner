import 'package:sqflite/sqflite.dart';
// ignore: depend_on_referenced_packages
import 'package:path/path.dart';

/// Helper untuk membuka dan mengelola database SQLite lokal.
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  /// Constructor khusus untuk pengujian dengan instance database in-memory.
  DatabaseHelper.forTesting(Database testDatabase) : _database = testDatabase;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'fruit_scanner.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: createSchema,
    );
  }

  /// Membuat skema tabel dan indeks riwayat pemindaian.
  static Future<void> createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE scan_history (
        id TEXT PRIMARY KEY,
        imagePath TEXT NOT NULL,
        label TEXT NOT NULL,
        fruitName TEXT NOT NULL,
        ripeness TEXT NOT NULL,
        confidence REAL NOT NULL,
        scannedAt TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_scan_history_scannedAt ON scan_history(scannedAt DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_scan_history_filter ON scan_history(fruitName, ripeness)',
    );
  }

  /// Tutup koneksi database.
  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
