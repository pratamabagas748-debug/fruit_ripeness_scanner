import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'viewmodels/scan_view_model.dart';
import 'viewmodels/history_view_model.dart';
import 'viewmodels/summary_view_model.dart';
import 'viewmodels/theme_view_model.dart';
import 'views/scan_page.dart';
import 'views/history_page.dart';
import 'views/summary_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FruitRipenessApp());
}

class FruitRipenessApp extends StatelessWidget {
  const FruitRipenessApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeViewModel()),
        ChangeNotifierProvider(create: (_) => ScanViewModel()),
        ChangeNotifierProvider(create: (_) => HistoryViewModel()),
        ChangeNotifierProvider(create: (_) => SummaryViewModel()),
      ],
      child: Consumer<ThemeViewModel>(
        builder: (context, themeVm, _) {
          return MaterialApp(
            title: 'Fruit Ripeness Scanner',
            debugShowCheckedModeBanner: false,
            themeMode: themeVm.themeMode,

            // Tema terang
            theme: ThemeData(
              useMaterial3: true,
              colorSchemeSeed: Colors.green,
              brightness: Brightness.light,
            ),

            // Tema gelap
            darkTheme: ThemeData(
              useMaterial3: true,
              colorSchemeSeed: Colors.green,
              brightness: Brightness.dark,
            ),

            home: const MainNavigation(),
          );
        },
      ),
    );
  }
}

/// Navigasi utama dengan BottomNavigationBar.
/// Memuat ulang data riwayat/ringkasan saat tab dipilih.
class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  final _pages = const [
    ScanPage(),
    HistoryPage(),
    SummaryPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);

          // Refresh data saat pindah ke tab Riwayat atau Ringkasan
          if (index == 1) {
            context.read<HistoryViewModel>().loadHistories();
          } else if (index == 2) {
            context.read<SummaryViewModel>().loadSummary();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.document_scanner_outlined),
            selectedIcon: Icon(Icons.document_scanner),
            label: 'Pindai',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Ringkasan',
          ),
        ],
      ),
      // Tombol toggle tema
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'theme_toggle',
        onPressed: () => context.read<ThemeViewModel>().toggleTheme(),
        tooltip: 'Ganti Tema',
        child: Consumer<ThemeViewModel>(
          builder: (_, themeVm, _) => Icon(
            themeVm.isDark ? Icons.light_mode : Icons.dark_mode,
          ),
        ),
      ),
    );
  }
}
