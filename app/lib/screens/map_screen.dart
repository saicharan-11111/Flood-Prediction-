/// FloodSense AI — Map Screen
/// 
/// Shows flood-prone areas with color-coded markers
/// using OpenStreetMap via flutter_map.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  List<_CityRisk> _cityRisks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCityRisks();
  }

  Future<void> _loadCityRisks() async {
    final api = context.read<ApiService>();
    await api.loadCities();

    final risks = <_CityRisk>[];
    for (final city in api.cities) {
      final result = await api.predict(
        city: city['name'],
        maxTemp: 30,
        minTemp: 20,
        rainfall: 100,
        humidity: 70,
        windSpeed: 10,
        cloudCoverage: 4,
        brightSunshine: 6,
        month: DateTime.now().month,
      );

      risks.add(_CityRisk(
        name: city['name'],
        lat: (city['lat'] as num).toDouble(),
        lon: (city['lon'] as num).toDouble(),
        probability: result != null
            ? (result['probability'] as num).toDouble()
            : 0.0,
        riskLevel: result?['risk_level'] ?? 'LOW',
      ));
    }

    if (mounted) {
      setState(() {
        _cityRisks = risks;
        _isLoading = false;
      });
    }
  }

  Color _getRiskColor(String risk) {
    switch (risk.toUpperCase()) {
      case 'CRITICAL':
        return const Color(0xFFEF4444);
      case 'HIGH':
        return const Color(0xFFF97316);
      case 'MEDIUM':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF10B981);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
          ).createShader(bounds),
          child: const Text(
            'Flood Risk Map',
            style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _isLoading = true);
              _loadCityRisks();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Map
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: const LatLng(22.0, 79.0),
                    initialZoom: 5.0,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                      subdomains: const ['a', 'b', 'c', 'd'],
                    ),
                    MarkerLayer(
                      markers: _cityRisks.map((city) {
                        final color = _getRiskColor(city.riskLevel);
                        final size = city.riskLevel == 'CRITICAL'
                            ? 30.0
                            : city.riskLevel == 'HIGH'
                                ? 26.0
                                : 22.0;

                        return Marker(
                          point: LatLng(city.lat, city.lon),
                          width: size + 40,
                          height: size + 20,
                          child: GestureDetector(
                            onTap: () => _showCityInfo(city),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF111827).withOpacity(0.9),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: color.withOpacity(0.5),
                                    ),
                                  ),
                                  child: Text(
                                    city.name,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: color,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  width: size * 0.6,
                                  height: size * 0.6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: color.withOpacity(0.8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: color.withOpacity(0.4),
                                        blurRadius: 8,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),

                // Loading overlay
                if (_isLoading)
                  Container(
                    color: Colors.black.withOpacity(0.5),
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Color(0xFF3B82F6)),
                          SizedBox(height: 16),
                          Text(
                            'Analyzing city risks...',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Legend
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF111827),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.08)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _legendItem('Low', const Color(0xFF10B981)),
                _legendItem('Medium', const Color(0xFFF59E0B)),
                _legendItem('High', const Color(0xFFF97316)),
                _legendItem('Critical', const Color(0xFFEF4444)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.6),
          ),
        ),
      ],
    );
  }

  void _showCityInfo(_CityRisk city) {
    final color = _getRiskColor(city.riskLevel);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111827),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              city.name,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Text(
                '${city.riskLevel} RISK — ${(city.probability * 100).toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _infoChip('📍 Lat', city.lat.toStringAsFixed(3)),
                _infoChip('📍 Lon', city.lon.toStringAsFixed(3)),
                _infoChip('📊 Prob', '${(city.probability * 100).toStringAsFixed(0)}%'),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.5),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}

class _CityRisk {
  final String name;
  final double lat;
  final double lon;
  final double probability;
  final String riskLevel;

  const _CityRisk({
    required this.name,
    required this.lat,
    required this.lon,
    required this.probability,
    required this.riskLevel,
  });
}
