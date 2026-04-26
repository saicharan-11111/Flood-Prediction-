/// FloodSense AI — API Service
/// 
/// Handles all communication with the Flask backend.
/// Uses ChangeNotifier for state management with Provider.

import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService extends ChangeNotifier {
  // ─── Configuration ────────────────────────────────────
  // Change this to your PC's IP address when running on a real device
  // Find your IP: Open CMD → ipconfig → IPv4 Address
  static const String baseUrl = 'http://10.0.2.2:5000'; // Android emulator
  // static const String baseUrl = 'http://192.168.1.100:5000'; // Real device

  // ─── State ────────────────────────────────────────────
  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Map<String, dynamic>? _stats;
  Map<String, dynamic>? get stats => _stats;

  Map<String, dynamic>? _features;
  Map<String, dynamic>? get features => _features;

  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> get history => _history;

  List<Map<String, dynamic>> _sensorData = [];
  List<Map<String, dynamic>> get sensorData => _sensorData;

  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> get cities => _cities;

  Map<String, dynamic>? _lastPrediction;
  Map<String, dynamic>? get lastPrediction => _lastPrediction;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  // ─── Connection Check ─────────────────────────────────
  Future<bool> checkConnection() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/'))
          .timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _isConnected = data['status'] == 'online';
        _error = null;
        notifyListeners();
        
        // Load initial data
        if (_isConnected) {
          await Future.wait([
            loadStats(),
            loadFeatures(),
            loadCities(),
            loadHistory(),
          ]);
        }
        return true;
      }
    } catch (e) {
      _isConnected = false;
      _error = 'Cannot connect to backend. Make sure Flask server is running.';
      notifyListeners();
    }
    return false;
  }

  // ─── Prediction ───────────────────────────────────────
  Future<Map<String, dynamic>?> predict({
    required String city,
    required double maxTemp,
    required double minTemp,
    required double rainfall,
    required double humidity,
    required double windSpeed,
    required double cloudCoverage,
    required double brightSunshine,
    required int month,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/predict'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'city': city,
          'max_temp': maxTemp,
          'min_temp': minTemp,
          'rainfall': rainfall,
          'humidity': humidity,
          'wind_speed': windSpeed,
          'cloud_coverage': cloudCoverage,
          'bright_sunshine': brightSunshine,
          'month': month,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        _lastPrediction = json.decode(response.body);
        _isLoading = false;
        notifyListeners();
        
        // Refresh history
        loadHistory();
        
        return _lastPrediction;
      } else {
        throw Exception('Prediction failed: ${response.statusCode}');
      }
    } catch (e) {
      _error = 'Prediction failed: $e';
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  // ─── Weather-based Prediction ─────────────────────────
  Future<Map<String, dynamic>?> predictFromWeather(String city) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/predict/weather'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'city': city}),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        _lastPrediction = json.decode(response.body);
        _isLoading = false;
        notifyListeners();
        loadHistory();
        return _lastPrediction;
      } else {
        throw Exception('Weather prediction failed');
      }
    } catch (e) {
      _error = 'Weather prediction failed: $e';
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  // ─── Weather ──────────────────────────────────────────
  Future<Map<String, dynamic>?> fetchWeather(String city) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/weather/$city'))
          .timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
    } catch (e) {
      debugPrint('Weather fetch error: $e');
    }
    return null;
  }

  // ─── Stats ────────────────────────────────────────────
  Future<void> loadStats() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/stats'))
          .timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        _stats = json.decode(response.body);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Stats load error: $e');
    }
  }

  // ─── Features ─────────────────────────────────────────
  Future<void> loadFeatures() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/features'))
          .timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        _features = json.decode(response.body);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Features load error: $e');
    }
  }

  // ─── Cities ───────────────────────────────────────────
  Future<void> loadCities() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/cities'))
          .timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _cities = List<Map<String, dynamic>>.from(data['cities']);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Cities load error: $e');
    }
  }

  // ─── History ──────────────────────────────────────────
  Future<void> loadHistory() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/history?limit=100'))
          .timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _history = List<Map<String, dynamic>>.from(data['predictions']);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('History load error: $e');
    }
  }

  // ─── Sensor Data ──────────────────────────────────────
  Future<void> loadSensorData() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/sensor/latest?limit=20'))
          .timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _sensorData = List<Map<String, dynamic>>.from(data['readings']);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Sensor data load error: $e');
    }
  }

  // ─── Helpers ──────────────────────────────────────────
  Color getRiskColor(String riskLevel) {
    switch (riskLevel.toUpperCase()) {
      case 'CRITICAL':
        return const Color(0xFFEF4444);
      case 'HIGH':
        return const Color(0xFFF97316);
      case 'MEDIUM':
        return const Color(0xFFF59E0B);
      case 'LOW':
        return const Color(0xFF10B981);
      default:
        return const Color(0xFF3B82F6);
    }
  }
}
