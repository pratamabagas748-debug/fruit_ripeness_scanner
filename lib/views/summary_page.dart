import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../utils/constants.dart';
import '../viewmodels/summary_view_model.dart';
import '../widgets/theme_toggle_button.dart';

/// Halaman ringkasan: grafik jumlah pindai per kelas.
class SummaryPage extends StatefulWidget {
  const SummaryPage({super.key});

  @override
  State<SummaryPage> createState() => _SummaryPageState();
}

class _SummaryPageState extends State<SummaryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SummaryViewModel>().loadSummary();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Consumer<SummaryViewModel>(
      builder: (context, vm, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ringkasan'),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Muat Ulang',
                onPressed: vm.loadSummary,
              ),
              const ThemeToggleButton(),
            ],
          ),
          body: vm.isLoading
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
                            Text(vm.error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: vm.loadSummary,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : vm.countPerLabel.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.bar_chart,
                                  size: 64,
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.4)),
                              const SizedBox(height: 16),
                              Text(
                                'Belum ada data',
                                style: TextStyle(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: 16),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Simpan hasil pindai untuk melihat ringkasan',
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.6),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Total scan
                              Card(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: colorScheme.primaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          Icons.analytics,
                                          size: 32,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Total Pemindaian',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge,
                                          ),
                                          Text(
                                            '${vm.totalScans}',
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
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Ringkasan per buah
                              _buildFruitSummaryRow(context, vm),

                              const SizedBox(height: 24),

                              // Grafik batang
                              Text(
                                'Jumlah per Kelas',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 12),
                              Card(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: SizedBox(
                                    height: 280,
                                    child: _buildBarChart(context, vm),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Daftar detail
                              Text(
                                'Detail per Kelas',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Card(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                child: Column(
                                  children: vm.countPerLabel.entries
                                      .map(
                                        (e) => ListTile(
                                          leading: CircleAvatar(
                                            radius: 18,
                                            backgroundColor:
                                                _colorForLabel(e.key)
                                                    .withValues(alpha: 0.15),
                                            child: Text(
                                              '${e.value}',
                                              style: TextStyle(
                                                color: _colorForLabel(e.key),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          title: Text(
                                            kDisplayNames[e.key] ?? e.key,
                                            style:
                                                const TextStyle(fontSize: 14),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
        );
      },
    );
  }

  /// Baris ringkasan cepat: jumlah per jenis buah.
  Widget _buildFruitSummaryRow(BuildContext context, SummaryViewModel vm) {
    final bananaCount = _sumByPrefix(vm.countPerLabel, 'banana');
    final tomatoCount = _sumByPrefix(vm.countPerLabel, 'tomato');
    final orangeCount = _sumByPrefix(vm.countPerLabel, 'orange');

    return Row(
      children: [
        _buildFruitCard(context, '🍌', 'Pisang', bananaCount, Colors.amber),
        const SizedBox(width: 8),
        _buildFruitCard(context, '🍅', 'Tomat', tomatoCount, Colors.red),
        const SizedBox(width: 8),
        _buildFruitCard(
            context, '🍊', 'Jeruk', orangeCount, Colors.deepOrange),
      ],
    );
  }

  int _sumByPrefix(Map<String, int> counts, String prefix) {
    return counts.entries
        .where((e) => e.key.startsWith(prefix))
        .fold<int>(0, (sum, e) => sum + e.value);
  }

  Widget _buildFruitCard(BuildContext context, String emoji, String name,
      int count, Color color) {
    return Expanded(
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 4),
              Text(
                '$count',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
              ),
              Text(
                name,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBarChart(BuildContext context, SummaryViewModel vm) {
    final entries = vm.countPerLabel.entries.toList();
    if (entries.isEmpty) return const SizedBox.shrink();

    final maxVal =
        entries.map((e) => e.value).reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxVal.toDouble() + 1,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final entry = entries[group.x];
              final name = kDisplayNames[entry.key] ?? entry.key;
              return BarTooltipItem(
                '$name\n${entry.value} pindai',
                const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        barGroups: entries.asMap().entries.map((mapEntry) {
          final index = mapEntry.key;
          final entry = mapEntry.value;
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: entry.value.toDouble(),
                color: _colorForLabel(entry.key),
                width: 14,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ],
          );
        }).toList(),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= entries.length) {
                  return const SizedBox.shrink();
                }
                final short = _shortLabel(entries[idx].key);
                return SideTitleWidget(
                  meta: meta,
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: Text(short, style: const TextStyle(fontSize: 9)),
                  ),
                );
              },
              reservedSize: 64,
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (value, meta) {
                if (value == value.roundToDouble()) {
                  return Text('${value.toInt()}',
                      style: const TextStyle(fontSize: 10));
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
      ),
    );
  }

  String _shortLabel(String label) {
    final fruit = kFruitNames[label];
    final stage = kRipenessStage[label];
    if (fruit != null && stage != null && fruit != '-') {
      final shortStage = switch (stage) {
        'Belum Matang' => 'Mentah',
        'Terlalu Matang' => 'Lewat',
        _ => stage,
      };
      return '$fruit\n$shortStage';
    }
    return kDisplayNames[label] ?? label;
  }

  Color _colorForLabel(String label) {
    if (label.startsWith('banana')) return Colors.amber;
    if (label.startsWith('tomato')) return Colors.red;
    if (label.startsWith('orange')) return Colors.deepOrange;
    return Colors.grey;
  }
}
