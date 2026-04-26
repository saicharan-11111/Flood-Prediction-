/// FloodSense AI — Home Screen
/// 
/// System overview with model performance stats,
/// feature importance chart, and recent prediction feed.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ApiService>(
      builder: (context, api, child) {
        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: () => api.checkConnection(),
              child: CustomScrollView(
                slivers: [
                  // App Bar
                  SliverAppBar(
                    floating: true,
                    title: Row(
                      children: [
                        const Text('🌊 ', style: TextStyle(fontSize: 24)),
                        const Text(
                          'FloodSense ',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                          ),
                        ),
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
                          ).createShader(bounds),
                          child: const Text(
                            'AI',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 22,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      // Connection status
                      Container(
                        margin: const EdgeInsets.only(right: 16),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: (api.isConnected
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFEF4444))
                              .withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: api.isConnected
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFEF4444),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              api.isConnected ? 'Online' : 'Offline',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: api.isConnected
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFEF4444),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // Content
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // Stats Cards
                        _buildStatsGrid(api),
                        const SizedBox(height: 20),

                        // Feature Importance
                        _buildFeatureImportance(api),
                        const SizedBox(height: 20),

                        // Recent Predictions
                        _buildRecentPredictions(api),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatsGrid(ApiService api) {
    final bestModel = api.stats?['best_model'] ?? '—';
    final results = api.stats?['results'] ?? {};
    final bestResult = results[bestModel] ?? {};

    final accuracy = bestResult['accuracy'] != null
        ? '${(bestResult['accuracy'] * 100).toStringAsFixed(1)}%'
        : '—';
    final rocAuc = bestResult['roc_auc']?.toStringAsFixed(4) ?? '—';

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _StatCard(
          icon: '🎯',
          value: accuracy,
          label: 'Model Accuracy',
          gradient: const [Color(0xFF3B82F6), Color(0xFF06B6D4)],
        ),
        _StatCard(
          icon: '📈',
          value: rocAuc,
          label: 'ROC-AUC Score',
          gradient: const [Color(0xFF8B5CF6), Color(0xFF3B82F6)],
        ),
        _StatCard(
          icon: '🔮',
          value: '${api.history.length}',
          label: 'Total Predictions',
          gradient: const [Color(0xFF10B981), Color(0xFF06B6D4)],
        ),
        _StatCard(
          icon: '🚨',
          value: '${api.history.where((p) => p['alert'] == true).length}',
          label: 'Active Alerts',
          gradient: const [Color(0xFFEF4444), Color(0xFFF59E0B)],
        ),
      ],
    );
  }

  Widget _buildFeatureImportance(ApiService api) {
    final importance = api.features?['feature_importance'] as Map<String, dynamic>?;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Feature Importance',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06B6D4).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'ML Insights',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF06B6D4),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (importance != null && importance.isNotEmpty)
              ...importance.entries.take(8).map((e) {
                final maxVal = importance.values
                    .fold<double>(0, (a, b) => a > (b as num).toDouble() ? a : (b as num).toDouble());
                final pct = ((e.value as num).toDouble() / maxVal * 100);
                return _FeatureBar(
                  name: _formatFeatureName(e.key),
                  value: (e.value as num).toDouble(),
                  percentage: pct,
                );
              })
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: Text(
                    'Connect to backend to see model data',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentPredictions(ApiService api) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Predictions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    '● Live Feed',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF10B981),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (api.history.isNotEmpty)
              ...api.history.take(5).map((p) => _RecentItem(prediction: p))
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    children: [
                      const Text('🌊', style: TextStyle(fontSize: 40)),
                      const SizedBox(height: 12),
                      Text(
                        'No predictions yet\nGo to Predict tab to start',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 14,
                        ),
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

  String _formatFeatureName(String name) {
    final names = {
      'Rainfall': '🌧️ Rainfall',
      'Relative_Humidity': '💧 Humidity',
      'Cloud_Coverage': '☁️ Clouds',
      'Wind_Speed': '💨 Wind',
      'Bright_Sunshine': '☀️ Sunshine',
      'Max_Temp': '🌡️ Max Temp',
      'Min_Temp': '🌡️ Min Temp',
      'LATITUDE': '📍 Latitude',
      'LONGITUDE': '📍 Longitude',
      'ALT': '⛰️ Altitude',
      'Month': '📅 Month',
      'Station_Encoded': '🏙️ Station',
    };
    return names[name] ?? name;
  }
}

// ─── Stat Card ──────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String icon;
  final String value;
  final String label;
  final List<Color> gradient;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 28)),
            const Spacer(),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withOpacity(0.5),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Feature Bar ────────────────────────────────────────────

class _FeatureBar extends StatelessWidget {
  final String name;
  final double value;
  final double percentage;

  const _FeatureBar({
    required this.name,
    required this.value,
    required this.percentage,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              name,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withOpacity(0.6),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 20,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: percentage / 100,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 50,
            child: Text(
              '${(value * 100).toStringAsFixed(1)}%',
              style: const TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: Color(0xFF06B6D4),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Recent Item ────────────────────────────────────────────

class _RecentItem extends StatelessWidget {
  final Map<String, dynamic> prediction;

  const _RecentItem({required this.prediction});

  @override
  Widget build(BuildContext context) {
    final riskLevel = prediction['risk_level'] ?? 'LOW';
    final api = context.read<ApiService>();
    final color = api.getRiskColor(riskLevel);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                prediction['city'] ?? 'Unknown',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _formatTime(prediction['timestamp']),
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withOpacity(0.4),
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$riskLevel · ${((prediction['probability'] ?? 0) * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(String? timestamp) {
    if (timestamp == null) return '';
    try {
      final dt = DateTime.parse(timestamp);
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return '';
    }
  }
}
