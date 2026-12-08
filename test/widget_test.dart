import 'dart:io';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fruit_ripeness_scanner/data/database_helper.dart';
import 'package:fruit_ripeness_scanner/data/history_repository.dart';
import 'package:fruit_ripeness_scanner/data/scan_image_storage.dart';
import 'package:fruit_ripeness_scanner/models/prediction_result.dart';
import 'package:fruit_ripeness_scanner/models/scan_history.dart';
import 'package:fruit_ripeness_scanner/viewmodels/history_view_model.dart';
import 'package:fruit_ripeness_scanner/viewmodels/summary_view_model.dart';
import 'package:fruit_ripeness_scanner/viewmodels/theme_view_model.dart';
import 'package:fruit_ripeness_scanner/views/history_page.dart';
import 'package:fruit_ripeness_scanner/views/result_page.dart';
import 'package:fruit_ripeness_scanner/views/summary_page.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Repository in-memory untuk widget test agar tidak terblokir Isolate FakeAsync.
class _FakeHistoryRepository extends HistoryRepository {
  final List<ScanHistory> _items = [];

  @override
  Future<ScanHistory> insert(ScanHistory history) async {
    _items.insert(0, history);
    return history;
  }

  @override
  Future<List<ScanHistory>> getFiltered({
    String? fruitName,
    String? ripeness,
  }) async {
    return _items.where((item) {
      if (fruitName != null && item.fruitName != fruitName) return false;
      if (ripeness != null && item.ripeness != ripeness) return false;
      return true;
    }).toList();
  }

  @override
  Future<void> deleteById(String id) async {
    _items.removeWhere((e) => e.id == id);
  }

  @override
  Future<void> deleteAll() async {
    _items.clear();
  }

  @override
  Future<Map<String, int>> getCountPerLabel() async {
    final counts = <String, int>{};
    for (final item in _items) {
      counts[item.label] = (counts[item.label] ?? 0) + 1;
    }
    return counts;
  }
}

void main() {
  sqfliteFfiInit();

  group('HistoryRepository & Database (SQLite)', () {
    late Database db;
    late Directory tempDocsDir;
    late Directory sourceDir;
    late HistoryRepository repository;

    setUp(() async {
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: DatabaseHelper.createSchema,
        ),
      );
      tempDocsDir = await Directory.systemTemp.createTemp('fruit_docs_');
      sourceDir = await Directory.systemTemp.createTemp('fruit_src_');

      repository = HistoryRepository(
        dbHelper: DatabaseHelper.forTesting(db),
        imageStorage: ScanImageStorage(
          directoryProvider: () async => tempDocsDir,
        ),
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDocsDir.exists()) await tempDocsDir.delete(recursive: true);
      if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
    });

    Future<String> createDummyImage(String name) async {
      final file = File('${sourceDir.path}/$name');
      await file.writeAsBytes([1, 2, 3, 4]);
      return file.path;
    }

    test('insert menyalin foto dan menyimpan data ke SQLite', () async {
      final srcPath = await createDummyImage('banana.jpg');
      final item = ScanHistory(
        id: 'scan-1',
        imagePath: srcPath,
        label: 'banana_ripe',
        fruitName: 'Pisang',
        ripeness: 'Matang',
        confidence: 0.92,
        scannedAt: DateTime(2026, 12, 5, 10, 0),
      );

      final persisted = await repository.insert(item);
      final all = await repository.getAll();

      expect(all.length, 1);
      expect(all.first.id, 'scan-1');
      expect(all.first.label, 'banana_ripe');
      expect(persisted.imagePath, contains('scan_images'));
      expect(await File(persisted.imagePath).exists(), isTrue);
    });

    test('filter berdasarkan buah, tahap, dan gabungan bekerja', () async {
      final srcPath = await createDummyImage('fruit.jpg');
      await repository.insert(ScanHistory(
        id: '1',
        imagePath: srcPath,
        label: 'banana_ripe',
        fruitName: 'Pisang',
        ripeness: 'Matang',
        confidence: 0.85,
        scannedAt: DateTime(2026, 12, 5, 9, 0),
      ));
      await repository.insert(ScanHistory(
        id: '2',
        imagePath: srcPath,
        label: 'tomato_ripe',
        fruitName: 'Tomat',
        ripeness: 'Matang',
        confidence: 0.88,
        scannedAt: DateTime(2026, 12, 5, 10, 0),
      ));
      await repository.insert(ScanHistory(
        id: '3',
        imagePath: srcPath,
        label: 'banana_unripe',
        fruitName: 'Pisang',
        ripeness: 'Belum Matang',
        confidence: 0.80,
        scannedAt: DateTime(2026, 12, 5, 11, 0),
      ));

      final byFruit = await repository.getFiltered(fruitName: 'Pisang');
      expect(byFruit.map((e) => e.id).toList(), ['3', '1']);

      final byRipeness = await repository.getFiltered(ripeness: 'Matang');
      expect(byRipeness.map((e) => e.id).toList(), ['2', '1']);

      final byBoth = await repository.getFiltered(
        fruitName: 'Pisang',
        ripeness: 'Matang',
      );
      expect(byBoth.map((e) => e.id).toList(), ['1']);
    });

    test('deleteById dan deleteAll menghapus record beserta file foto',
        () async {
      final srcPath = await createDummyImage('img.jpg');
      final p1 = await repository.insert(ScanHistory(
        id: '1',
        imagePath: srcPath,
        label: 'orange_ripe',
        fruitName: 'Jeruk',
        ripeness: 'Matang',
        confidence: 0.9,
        scannedAt: DateTime(2026, 12, 5, 10, 0),
      ));
      final p2 = await repository.insert(ScanHistory(
        id: '2',
        imagePath: srcPath,
        label: 'tomato_overripe',
        fruitName: 'Tomat',
        ripeness: 'Terlalu Matang',
        confidence: 0.75,
        scannedAt: DateTime(2026, 12, 5, 11, 0),
      ));

      await repository.deleteById('1');
      expect((await repository.getAll()).length, 1);
      expect(await File(p1.imagePath).exists(), isFalse);
      expect(await File(p2.imagePath).exists(), isTrue);

      await repository.deleteAll();
      expect(await repository.getAll(), isEmpty);
      expect(await File(p2.imagePath).exists(), isFalse);
    });

    test('HistoryViewModel dan SummaryViewModel sinkron dengan DB', () async {
      final srcPath = await createDummyImage('test.jpg');
      final historyVm = HistoryViewModel(repository: repository);
      final summaryVm = SummaryViewModel(repository: repository);

      final saved = await historyVm.saveScanResult(
        result: const PredictionResult(label: 'orange_ripe', confidence: 0.91),
        sourceImagePath: srcPath,
      );
      await historyVm.saveScanResult(
        result:
            const PredictionResult(label: 'banana_unripe', confidence: 0.78),
        sourceImagePath: srcPath,
      );

      expect(saved, isTrue);
      expect(historyVm.histories.length, 2);

      await summaryVm.loadSummary();
      expect(summaryVm.totalScans, 2);
      expect(
        summaryVm.countPerLabel.keys.toList(),
        ['banana_unripe', 'orange_ripe'],
      );
    });
  });

  group('HistoryPage & SummaryPage Widget Tests', () {
    testWidgets('HistoryPage menampilkan daftar, filter, dan buka detail',
        (tester) async {
      final fakeRepo = _FakeHistoryRepository();
      final historyVm = HistoryViewModel(repository: fakeRepo);
      await historyVm.saveScanResult(
        result: const PredictionResult(label: 'tomato_ripe', confidence: 0.87),
        sourceImagePath: '/nonexistent/tomato.jpg',
      );
      await historyVm.saveScanResult(
        result: const PredictionResult(label: 'banana_ripe', confidence: 0.91),
        sourceImagePath: '/nonexistent/banana.jpg',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: historyVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: const MaterialApp(home: HistoryPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tomat - Matang'), findsOneWidget);
      expect(find.text('Pisang - Matang'), findsOneWidget);
      expect(find.text('2 hasil ditemukan'), findsOneWidget);

      await historyVm.setFilterFruit('Tomat');
      await tester.pumpAndSettle();

      expect(find.text('Tomat - Matang'), findsOneWidget);
      expect(find.text('Pisang - Matang'), findsNothing);

      await tester.tap(find.byTooltip('Reset Filter'));
      await tester.pumpAndSettle();
      expect(find.text('2 hasil ditemukan'), findsOneWidget);

      await tester.tap(find.text('Tomat - Matang'));
      await tester.pumpAndSettle();

      expect(find.byType(ResultPage), findsOneWidget);
      expect(find.text('Detail Riwayat'), findsOneWidget);
    });

    testWidgets('SummaryPage menampilkan total dan grafik batang',
        (tester) async {
      final fakeRepo = _FakeHistoryRepository();
      final historyVm = HistoryViewModel(repository: fakeRepo);
      final summaryVm = SummaryViewModel(repository: fakeRepo);

      await historyVm.saveScanResult(
        result: const PredictionResult(label: 'banana_ripe', confidence: 0.94),
        sourceImagePath: '/nonexistent/banana.jpg',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: summaryVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: const MaterialApp(home: SummaryPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total Pemindaian'), findsOneWidget);
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.text('Pisang - Matang'), findsOneWidget);
    });
  });
}
