/// FloodSense AI — Predict Screen
/// 
/// City selection, manual feature sliders, live weather fetch,
/// and risk gauge display with prediction results.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../widgets/risk_gauge.dart';
import '../widgets/feature_input.dart';

class PredictScreen extends StatefulWidget {
  const PredictScreen({super.key});

  @override
  State<PredictScreen> createState() => _PredictScreenState();
}

class _PredictScreenState extends State<PredictScreen> {
  String _selectedCity = 'Mumbai';
  double _maxTemp = 30;
  double _minTemp = 20;
  double _rainfall = 100;
  double _humidity = 70;
  double _windSpeed = 10;
  double _cloudCoverage = 4;
  double _brightSunshine = 6;
  int _month = DateTime.now().month;

  Map<String, dynamic>? _result;
  bool _isFetchingWeather = false;

  final List<String> _cities = [
    'Mumbai', 'Chennai', 'Kolkata', 'Patna', 'Guwahati',
    'Hyderabad', 'Kochi', 'Lucknow', 'Bhopal', 'Jaipur',
    'Delhi', 'Bengaluru', 'Pune', 'Ahmedabad', 'Surat',
  ];

  Future<void> _fetchWeather() async {
    setState(() => _isFetchingWeather = true);
    
    final api = context.read<ApiService>();
    final weather = await api.fetchWeather(_selectedCity);
    
    if (weather != null && mounted) {
      setState(() {
        _maxTemp = (weather['temp_max'] as num).toDouble().clamp(15, 45);
        _minTemp = (weather['temp_min'] as num).toDouble().clamp(5, 30);
        _rainfall = (weather['rainfall'] as num).toDouble().clamp(0, 800);
        _humidity = (weather['humidity'] as num).toDouble().clamp(20, 100);
        _windSpeed = (weather['wind_speed'] as num).toDouble().clamp(0, 50);
        _cloudCoverage = (weather['clouds'] as num).toDouble().clamp(0, 8);
        _brightSunshine = (10 - _cloudCoverage).clamp(0, 12);
        _month = DateTime.now().month;
      });
    }
    
    if (mounted) setState(() => _isFetchingWeather = false);
  }

  Future<void> _runPrediction() async {
    final api = context.read<ApiService>();
    final result = await api.predict(
      city: _selectedCity,
      maxTemp: _maxTemp,
      minTemp: _minTemp,
      rainfall: _rainfall,
      humidity: _humidity,
      windSpeed: _windSpeed,
      cloudCoverage: _cloudCoverage,
      brightSunshine: _brightSunshine,
      month: _month,
    );

    if (result != null && mounted) {
      setState(() => _result = result);

      // Show alert dialog for high risk
      if (result['alert'] == true) {
        _showAlertDialog(result);
      }
    }
  }

  void _showAlertDialog(Map<String, dynamic> result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: const Color(0xFFEF4444).withOpacity(0.3),
          ),
        ),
        title: const Row(
          children: [
            Text('⚠️ ', style: TextStyle(fontSize: 28)),
            Text(
              'Flood Warning!',
              style: TextStyle(
                color: Color(0xFFEF4444),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Text(
          '${result['city']} has a ${((result['probability'] ?? 0) * 100).toStringAsFixed(0)}% '
          'flood probability.\n\nRisk Level: ${result['risk_level']}\n\n'
          'Take necessary precautions immediately.',
          style: TextStyle(
            color: Colors.white.withOpacity(0.7),
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFEF4444), Color(0xFFF59E0B)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Acknowledge',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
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
                'Flood Prediction',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // City Selection
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select City',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.08),
                                  ),
                                ),
                                child: DropdownButton<String>(
                                  value: _selectedCity,
                                  isExpanded: true,
                                  underline: const SizedBox(),
                                  dropdownColor: const Color(0xFF1E293B),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                  items: _cities.map((city) {
                                    return DropdownMenuItem(
                                      value: city,
                                      child: Text(city),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() => _selectedCity = value!);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              onPressed: _isFetchingWeather ? null : _fetchWeather,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withOpacity(0.05),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: Colors.white.withOpacity(0.08),
                                  ),
                                ),
                              ),
                              icon: _isFetchingWeather
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF06B6D4),
                                      ),
                                    )
                                  : const Text('🌤️'),
                              label: Text(
                                _isFetchingWeather ? 'Loading...' : 'Weather',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Feature Inputs
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Weather Parameters',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FeatureInput(
                          label: 'Max Temperature',
                          icon: '🌡️',
                          value: _maxTemp,
                          min: 15,
                          max: 45,
                          unit: '°C',
                          divisions: 60,
                          onChanged: (v) => setState(() => _maxTemp = v),
                        ),
                        FeatureInput(
                          label: 'Min Temperature',
                          icon: '🌡️',
                          value: _minTemp,
                          min: 5,
                          max: 30,
                          unit: '°C',
                          divisions: 50,
                          onChanged: (v) => setState(() => _minTemp = v),
                        ),
                        FeatureInput(
                          label: 'Rainfall',
                          icon: '🌧️',
                          value: _rainfall,
                          min: 0,
                          max: 800,
                          unit: 'mm',
                          divisions: 160,
                          onChanged: (v) => setState(() => _rainfall = v),
                        ),
                        FeatureInput(
                          label: 'Humidity',
                          icon: '💧',
                          value: _humidity,
                          min: 20,
                          max: 100,
                          unit: '%',
                          divisions: 80,
                          onChanged: (v) => setState(() => _humidity = v),
                        ),
                        FeatureInput(
                          label: 'Wind Speed',
                          icon: '💨',
                          value: _windSpeed,
                          min: 0,
                          max: 50,
                          unit: 'km/h',
                          onChanged: (v) => setState(() => _windSpeed = v),
                        ),
                        FeatureInput(
                          label: 'Cloud Coverage',
                          icon: '☁️',
                          value: _cloudCoverage,
                          min: 0,
                          max: 8,
                          unit: 'oktas',
                          divisions: 16,
                          onChanged: (v) => setState(() => _cloudCoverage = v),
                        ),
                        FeatureInput(
                          label: 'Bright Sunshine',
                          icon: '☀️',
                          value: _brightSunshine,
                          min: 0,
                          max: 12,
                          unit: 'hrs',
                          divisions: 24,
                          onChanged: (v) => setState(() => _brightSunshine = v),
                        ),
                        FeatureInput(
                          label: 'Month',
                          icon: '📅',
                          value: _month.toDouble(),
                          min: 1,
                          max: 12,
                          unit: '',
                          divisions: 11,
                          onChanged: (v) => setState(() => _month = v.round()),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Predict Button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: api.isLoading ? null : _runPrediction,
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: api.isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('🔮 ', style: TextStyle(fontSize: 20)),
                                  Text(
                                    'Run Prediction',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Result
                if (_result != null) _buildResultCard(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildResultCard() {
    final probability = (_result!['probability'] as num).toDouble();
    final riskLevel = _result!['risk_level'] as String;
    final api = context.read<ApiService>();
    final riskColor = api.getRiskColor(riskLevel);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text(
              'Prediction Result',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            
            RiskGauge(
              probability: probability,
              riskLevel: riskLevel,
              riskColor: riskColor,
              size: 180,
            ),
            
            const SizedBox(height: 16),
            
            // Risk Level Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              decoration: BoxDecoration(
                color: riskColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: riskColor.withOpacity(0.3)),
              ),
              child: Text(
                '$riskLevel RISK',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: riskColor,
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Details
            _detailRow('City', _result!['city']),
            _detailRow('Flood', _result!['flood'] == true ? '⚠️ YES' : '✅ NO'),
            _detailRow('Probability', '${(probability * 100).toStringAsFixed(1)}%'),
            _detailRow('Rainfall', '${_result!['features_used']['Rainfall']} mm'),
            _detailRow('Humidity', '${_result!['features_used']['Relative_Humidity']}%'),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 14,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}
