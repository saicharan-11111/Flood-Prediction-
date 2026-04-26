/// FloodSense AI — History Screen
/// 
/// Displays past predictions with risk indicators,
/// trend analysis, and detailed prediction logs.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    context.read<ApiService>().loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ApiService>(
      builder: (context, api, child) {
        return Scaffold(
          appBar: AppBar(
            title: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
              ).createShader(bounds),
              child: const Text(
                'Prediction History',
                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () => api.loadHistory(),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => api.loadHistory(),
            child: api.history.isEmpty
                ? _buildEmptyState()
                : CustomScrollView(
                    slivers: [
                      // Summary Cards
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: _buildSummary(api),
                        ),
                      ),

                      // Trend Chart
                      if (api.history.length > 2)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: _buildTrendChart(api),
                          ),
                        ),

                      // Predictions List
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'All Predictions',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${api.history.length} total',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white.withOpacity(0.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final prediction = api.history[index];
                              return _buildPredictionTile(prediction, api);
                            },
                            childCount: api.history.length,
                          ),
                        ),
                      ),

                      const SliverToBoxAdapter(
                        child: SizedBox(height: 20),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('📜', style: TextStyle(fontSize: 60)),
          const SizedBox(height: 16),
          Text(
            'No prediction history yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Make a prediction to see it here',
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(ApiService api) {
    final total = api.history.length;
    final floods = api.history.where((p) => p['flood'] == true).length;
    final alerts = api.history.where((p) => p['alert'] == true).length;
    final avgProb = total > 0
        ? api.history.fold<double>(
                0, (sum, p) => sum + ((p['probability'] as num?)?.toDouble() ?? 0)) /
            total
        : 0.0;

    return Row(
      children: [
        Expanded(
          child: _SummaryChip(
            label: 'Total',
            value: '$total',
            color: const Color(0xFF3B82F6),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryChip(
            label: 'Floods',
            value: '$floods',
            color: const Color(0xFFEF4444),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryChip(
            label: 'Alerts',
            value: '$alerts',
            color: const Color(0xFFF59E0B),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryChip(
            label: 'Avg Risk',
            value: '${(avgProb * 100).toStringAsFixed(0)}%',
            color: const Color(0xFF10B981),
          ),
        ),
      ],
    );
  }

  Widget _buildTrendChart(ApiService api) {
    final recent = api.history.take(20).toList().reversed.toList();
    final spots = List.generate(recent.length, (i) {
      final prob = (recent[i]['probability'] as num?)?.toDouble() ?? 0;
      return FlSpot(i.toDouble(), prob * 100);
    });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Risk Trend',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 150,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 25,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: Colors.white.withOpacity(0.05),
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 35,
                        interval: 25,
                        getTitlesWidget: (value, meta) => Text(
                          '${value.toInt()}%',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.white.withOpacity(0.3),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  minY: 0,
                  maxY: 100,
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: const Color(0xFF3B82F6),
                      barWidth: 2.5,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, bar, index) {
                          final color = spot.y > 60
                              ? const Color(0xFFEF4444)
                              : spot.y > 40
                                  ? const Color(0xFFF59E0B)
                                  : const Color(0xFF10B981);
                          return FlDotCirclePainter(
                            radius: 3,
                            color: color,
                            strokeWidth: 0,
                          );
                        },
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF3B82F6).withOpacity(0.15),
                            const Color(0xFF3B82F6).withOpacity(0.0),
                          ],
                        ),
                      ),
                    ),
                    // Danger threshold line
                    LineChartBarData(
                      spots: List.generate(
                        recent.length,
                        (i) => FlSpot(i.toDouble(), 60),
                      ),
                      isCurved: false,
                      color: const Color(0xFFEF4444).withOpacity(0.3),
                      barWidth: 1,
                      dashArray: [5, 5],
                      dotData: const FlDotData(show: false),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionTile(Map<String, dynamic> prediction, ApiService api) {
    final riskLevel = prediction['risk_level'] ?? 'LOW';
    final color = api.getRiskColor(riskLevel);
    final probability = (prediction['probability'] as num?)?.toDouble() ?? 0;
    final city = prediction['city'] ?? 'Unknown';
    final timestamp = prediction['timestamp'] ?? '';
    final features = prediction['features_used'] as Map<String, dynamic>?;

    String formattedTime = '';
    try {
      final dt = DateTime.parse(timestamp);
      formattedTime =
          '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: prediction['alert'] == true
              ? color.withOpacity(0.3)
              : Colors.white.withOpacity(0.06),
        ),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              prediction['flood'] == true ? '⚠️' : '✅',
              style: const TextStyle(fontSize: 20),
            ),
          ),
        ),
        title: Row(
          children: [
            Text(
              city,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                riskLevel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text(
          formattedTime,
          style: TextStyle(
            fontSize: 11,
            fontFamily: 'monospace',
            color: Colors.white.withOpacity(0.3),
          ),
        ),
        trailing: Text(
          '${(probability * 100).toStringAsFixed(0)}%',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: color,
            fontFamily: 'monospace',
          ),
        ),
        children: [
          if (features != null) ...[
            const Divider(color: Colors.white10),
            _featureRow('Rainfall', '${features['Rainfall']} mm'),
            _featureRow('Humidity', '${features['Relative_Humidity']}%'),
            _featureRow('Max Temp', '${features['Max_Temp']}°C'),
            _featureRow('Wind Speed', '${features['Wind_Speed']} km/h'),
            _featureRow('Clouds', '${features['Cloud_Coverage']} oktas'),
          ],
        ],
      ),
    );
  }

  Widget _featureRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.5),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: color,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }
}
