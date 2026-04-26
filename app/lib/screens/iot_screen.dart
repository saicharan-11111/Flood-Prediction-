/// FloodSense AI — IoT Live Screen
/// 
/// Real-time sensor data display from ESP32 with
/// live value cards and sensor history chart.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';

class IoTScreen extends StatefulWidget {
  const IoTScreen({super.key});

  @override
  State<IoTScreen> createState() => _IoTScreenState();
}

class _IoTScreenState extends State<IoTScreen> {
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    // Initial load
    context.read<ApiService>().loadSensorData();
    
    // Poll every 5 seconds
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        context.read<ApiService>().loadSensorData();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ApiService>(
      builder: (context, api, child) {
        final readings = api.sensorData;
        final latest = readings.isNotEmpty ? readings.first : null;

        return Scaffold(
          appBar: AppBar(
            title: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
              ).createShader(bounds),
              child: const Text(
                'IoT Live Monitor',
                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 16),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '● ',
                      style: TextStyle(
                        color: Color(0xFF10B981),
                        fontSize: 10,
                      ),
                    ),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF10B981),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Sensor Value Cards
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.3,
                  children: [
                    _SensorCard(
                      icon: '📏',
                      label: 'Water Level',
                      value: latest?['water_level']?.toStringAsFixed(1) ?? '—',
                      unit: 'cm',
                      color: const Color(0xFF3B82F6),
                      isAlert: (latest?['water_level'] ?? 0) > 150,
                    ),
                    _SensorCard(
                      icon: '🌡️',
                      label: 'Temperature',
                      value: latest?['temperature']?.toStringAsFixed(1) ?? '—',
                      unit: '°C',
                      color: const Color(0xFFEF4444),
                    ),
                    _SensorCard(
                      icon: '💧',
                      label: 'Humidity',
                      value: latest?['humidity']?.toStringAsFixed(1) ?? '—',
                      unit: '%',
                      color: const Color(0xFF10B981),
                    ),
                    _SensorCard(
                      icon: '🌧️',
                      label: 'Rain Intensity',
                      value: latest?['rain_intensity']?.toStringAsFixed(1) ?? '—',
                      unit: '%',
                      color: const Color(0xFFF59E0B),
                      isAlert: (latest?['rain_intensity'] ?? 0) > 70,
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Sensor Chart
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Sensor History',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${readings.length} readings',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withOpacity(0.4),
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 250,
                          child: readings.length > 1
                              ? _buildChart(readings)
                              : Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Text(
                                        '📡',
                                        style: TextStyle(fontSize: 40),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Waiting for sensor data...\nConnect ESP32 to start',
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
                        const SizedBox(height: 12),
                        // Legend
                        Wrap(
                          spacing: 16,
                          children: [
                            _chartLegend('Water Level', const Color(0xFF3B82F6)),
                            _chartLegend('Temperature', const Color(0xFFEF4444)),
                            _chartLegend('Humidity', const Color(0xFF10B981)),
                            _chartLegend('Rain', const Color(0xFFF59E0B)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Device Info
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Device Info',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _infoRow('Device ID', latest?['device_id'] ?? 'ESP32_001'),
                        _infoRow('Last Update', latest?['timestamp'] ?? 'Never'),
                        _infoRow('Rain Detected',
                            latest?['rain_detected'] == true ? '🌧️ Yes' : '☀️ No'),
                        _infoRow('Status', readings.isNotEmpty ? '🟢 Active' : '🔴 Inactive'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChart(List<Map<String, dynamic>> readings) {
    final reversed = readings.reversed.toList();

    List<FlSpot> makeSpots(String key) {
      return List.generate(reversed.length, (i) {
        return FlSpot(i.toDouble(), (reversed[i][key] as num?)?.toDouble() ?? 0);
      });
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 20,
          getDrawingHorizontalLine: (value) => FlLine(
            color: Colors.white.withOpacity(0.05),
            strokeWidth: 1,
          ),
        ),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          _lineData(makeSpots('water_level'), const Color(0xFF3B82F6)),
          _lineData(makeSpots('temperature'), const Color(0xFFEF4444)),
          _lineData(makeSpots('humidity'), const Color(0xFF10B981)),
          _lineData(makeSpots('rain_intensity'), const Color(0xFFF59E0B)),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => const Color(0xFF1E293B),
          ),
        ),
      ),
    );
  }

  LineChartBarData _lineData(List<FlSpot> spots, Color color) {
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      color: color,
      barWidth: 2,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        color: color.withOpacity(0.05),
      ),
    );
  }

  Widget _chartLegend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withOpacity(0.5),
          ),
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 13,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _SensorCard extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final String unit;
  final Color color;
  final bool isAlert;

  const _SensorCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    this.isAlert = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isAlert
              ? const Color(0xFFEF4444).withOpacity(0.5)
              : Colors.white.withOpacity(0.08),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
                color: isAlert ? const Color(0xFFEF4444) : color,
                letterSpacing: -1,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withOpacity(0.5),
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              unit,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withOpacity(0.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
