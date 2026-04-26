"""
FloodSense AI — Flask Backend API
Serves flood predictions, weather data, sensor data, and history.
"""

import os
import json
import datetime
import requests
import numpy as np
from flask import Flask, request, jsonify
from flask_cors import CORS
import joblib

# ─── APP CONFIGURATION ──────────────────────────────────────
app = Flask(__name__)
CORS(app)

# Paths
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
ML_DIR = os.path.join(BASE_DIR, '..', 'ml')
MODEL_PATH = os.path.join(ML_DIR, 'flood_model.pkl')
SCALER_PATH = os.path.join(ML_DIR, 'scaler.pkl')
ENCODER_PATH = os.path.join(ML_DIR, 'label_encoder.pkl')
REPORT_PATH = os.path.join(ML_DIR, 'accuracy_report.json')
FEATURE_IMP_PATH = os.path.join(ML_DIR, 'feature_importance.json')
HISTORY_PATH = os.path.join(BASE_DIR, 'prediction_history.json')
SENSOR_DATA_PATH = os.path.join(BASE_DIR, 'sensor_data.json')

# OpenWeatherMap API Key
OWM_API_KEY = os.environ.get('OWM_API_KEY', 'c5cb39a3bb3d21462a52b7cab67ba656')

# ─── LOAD MODEL & ARTIFACTS ─────────────────────────────────
print("[INFO] FloodSense AI Backend Starting...")

try:
    model = joblib.load(MODEL_PATH)
    scaler = joblib.load(SCALER_PATH)
    label_encoder = joblib.load(ENCODER_PATH)
    print("[OK] Model loaded successfully")
except Exception as e:
    print(f"[WARN] Model loading failed: {e}")
    model = None
    scaler = None
    label_encoder = None

try:
    with open(REPORT_PATH, 'r') as f:
        accuracy_report = json.load(f)
    print("[OK] Accuracy report loaded")
except:
    accuracy_report = {}

try:
    with open(FEATURE_IMP_PATH, 'r') as f:
        feature_importance = json.load(f)
    print("[OK] Feature importance loaded")
except:
    feature_importance = {}

# Feature columns (must match training — v2.0 simplified features)
FEATURE_COLUMNS = [
    'Temperature', 'Relative_Humidity', 'Rainfall',
    'Wind_Speed', 'Cloud_Coverage', 'Water_Level'
]

# City database with coordinates — Major Indian cities (flood-prone regions)
CITIES = {
    # Metro cities
    'Mumbai': {'lat': 19.076, 'lon': 72.877, 'alt': 14},
    'Delhi': {'lat': 28.704, 'lon': 77.102, 'alt': 216},
    'Kolkata': {'lat': 22.572, 'lon': 88.363, 'alt': 9},
    'Chennai': {'lat': 13.083, 'lon': 80.270, 'alt': 6},
    'Bengaluru': {'lat': 12.971, 'lon': 77.594, 'alt': 920},
    'Hyderabad': {'lat': 17.385, 'lon': 78.486, 'alt': 542},
    # Flood-prone regions
    'Patna': {'lat': 25.612, 'lon': 85.144, 'alt': 53},
    'Guwahati': {'lat': 26.144, 'lon': 91.736, 'alt': 55},
    'Lucknow': {'lat': 26.846, 'lon': 80.946, 'alt': 123},
    'Varanasi': {'lat': 25.321, 'lon': 82.987, 'alt': 81},
    'Bhopal': {'lat': 23.259, 'lon': 77.412, 'alt': 527},
    'Kochi': {'lat': 9.931, 'lon': 76.267, 'alt': 3},
    'Surat': {'lat': 21.170, 'lon': 72.831, 'alt': 13},
    'Ahmedabad': {'lat': 23.022, 'lon': 72.571, 'alt': 53},
    'Pune': {'lat': 18.520, 'lon': 73.856, 'alt': 560},
    'Jaipur': {'lat': 26.912, 'lon': 75.787, 'alt': 431},
    'Nagpur': {'lat': 21.145, 'lon': 79.088, 'alt': 310},
    'Visakhapatnam': {'lat': 17.686, 'lon': 83.218, 'alt': 45},
    'Thiruvananthapuram': {'lat': 8.524, 'lon': 76.936, 'alt': 10},
    'Coimbatore': {'lat': 11.016, 'lon': 76.955, 'alt': 411},
    'Dehradun': {'lat': 30.316, 'lon': 78.032, 'alt': 640},
    'Ranchi': {'lat': 23.344, 'lon': 85.309, 'alt': 651},
    'Bhubaneswar': {'lat': 20.296, 'lon': 85.824, 'alt': 45},
    'Imphal': {'lat': 24.817, 'lon': 93.950, 'alt': 786},
    'Agartala': {'lat': 23.831, 'lon': 91.286, 'alt': 16},
}

# ─── HELPER FUNCTIONS ───────────────────────────────────────

def get_risk_level(probability):
    """Convert flood probability to risk level."""
    if probability >= 0.8:
        return 'CRITICAL'
    elif probability >= 0.6:
        return 'HIGH'
    elif probability >= 0.4:
        return 'MEDIUM'
    else:
        return 'LOW'

def get_risk_color(risk_level):
    """Get color for risk level."""
    colors = {
        'CRITICAL': '#ff1744',
        'HIGH': '#ff9100',
        'MEDIUM': '#ffd600',
        'LOW': '#00e676'
    }
    return colors.get(risk_level, '#ffffff')

def load_history():
    """Load prediction history from file."""
    try:
        with open(HISTORY_PATH, 'r') as f:
            return json.load(f)
    except:
        return []

def save_history(history):
    """Save prediction history to file."""
    with open(HISTORY_PATH, 'w') as f:
        json.dump(history, f, indent=2)

def load_sensor_data():
    """Load sensor data from file."""
    try:
        with open(SENSOR_DATA_PATH, 'r') as f:
            return json.load(f)
    except:
        return []

def save_sensor_data(data):
    """Save sensor data to file."""
    with open(SENSOR_DATA_PATH, 'w') as f:
        json.dump(data, f, indent=2)

def fetch_weather(city):
    """Fetch weather data from OpenWeatherMap API."""
    try:
        # Get city coordinates
        city_info = CITIES.get(city, None)
        if city_info:
            lat, lon = city_info['lat'], city_info['lon']
        else:
            # Try geocoding
            geo_url = f"http://api.openweathermap.org/geo/1.0/direct?q={city}&limit=1&appid={OWM_API_KEY}"
            geo_resp = requests.get(geo_url, timeout=5)
            if geo_resp.status_code == 200 and geo_resp.json():
                geo = geo_resp.json()[0]
                lat, lon = geo['lat'], geo['lon']
            else:
                return None

        url = f"https://api.openweathermap.org/data/2.5/weather?lat={lat}&lon={lon}&appid={OWM_API_KEY}&units=metric"
        resp = requests.get(url, timeout=5)
        
        if resp.status_code == 200:
            data = resp.json()
            weather = {
                'city': city,
                'temperature': data['main']['temp'],
                'temp_max': data['main']['temp_max'],
                'temp_min': data['main']['temp_min'],
                'humidity': data['main']['humidity'],
                'wind_speed': data['wind']['speed'],
                'clouds': data['clouds']['all'] / 12.5,  # Convert % to oktas
                'rainfall': data.get('rain', {}).get('1h', 0) * 30,  # Estimate monthly
                'description': data['weather'][0]['description'],
                'icon': data['weather'][0]['icon'],
                'lat': lat,
                'lon': lon,
                'timestamp': datetime.datetime.now().isoformat()
            }
            return weather
        return None
    except Exception as e:
        print(f"Weather API error: {e}")
        return None


# ─── API ROUTES ──────────────────────────────────────────────

@app.route('/')
def home():
    """API health check."""
    return jsonify({
        'status': 'online',
        'service': 'FloodSense AI Backend',
        'version': '1.0.0',
        'model_loaded': model is not None,
        'endpoints': [
            'POST /predict',
            'GET /api/weather/<city>',
            'GET /api/features',
            'GET /api/stats',
            'GET /api/history',
            'POST /api/sensor',
            'GET /api/cities',
            'GET /api/sensor/latest'
        ]
    })


@app.route('/predict', methods=['POST'])
def predict():
    """Run flood prediction using 6 simplified features."""
    if model is None:
        return jsonify({'error': 'Model not loaded'}), 500

    try:
        data = request.json
        city = data.get('city', 'Mumbai')

        # Build feature vector (6 features matching ESP32 sensors)
        features = {
            'Temperature': float(data.get('temperature', data.get('max_temp', 30))),
            'Relative_Humidity': float(data.get('humidity', 70)),
            'Rainfall': float(data.get('rainfall', 100)),
            'Wind_Speed': float(data.get('wind_speed', 10)),
            'Cloud_Coverage': float(data.get('cloud_coverage', 4)),
            'Water_Level': float(data.get('water_level', 0))
        }

        # Create feature array in correct order
        feature_array = np.array([[features[col] for col in FEATURE_COLUMNS]])
        
        # Predict
        prediction = int(model.predict(feature_array)[0])
        probability = float(model.predict_proba(feature_array)[0][1])
        risk_level = get_risk_level(probability)
        risk_color = get_risk_color(risk_level)

        result = {
            'prediction': prediction,
            'probability': round(probability, 4),
            'risk_level': risk_level,
            'risk_color': risk_color,
            'flood': prediction == 1,
            'city': city,
            'features_used': features,
            'timestamp': datetime.datetime.now().isoformat(),
            'alert': risk_level in ['HIGH', 'CRITICAL']
        }

        # Save to history
        history = load_history()
        history.append(result)
        history = history[-500:]
        save_history(history)

        return jsonify(result)

    except Exception as e:
        return jsonify({'error': str(e)}), 400


@app.route('/api/weather/<city>', methods=['GET'])
def get_weather(city):
    """Fetch live weather data for a city."""
    weather = fetch_weather(city)
    if weather:
        return jsonify(weather)
    return jsonify({'error': f'Could not fetch weather for {city}'}), 404


@app.route('/api/features', methods=['GET'])
def get_features():
    """Get feature names and statistics."""
    return jsonify({
        'feature_columns': FEATURE_COLUMNS,
        'feature_ranges': {
            'Temperature': {'min': 15, 'max': 45, 'default': 30, 'unit': '°C'},
            'Relative_Humidity': {'min': 20, 'max': 100, 'default': 70, 'unit': '%'},
            'Rainfall': {'min': 0, 'max': 800, 'default': 100, 'unit': 'mm'},
            'Wind_Speed': {'min': 0, 'max': 50, 'default': 10, 'unit': 'km/h'},
            'Cloud_Coverage': {'min': 0, 'max': 8, 'default': 4, 'unit': 'oktas'},
            'Water_Level': {'min': 0, 'max': 200, 'default': 0, 'unit': 'cm'},
        },
        'feature_importance': feature_importance
    })


@app.route('/api/stats', methods=['GET'])
def get_stats():
    """Get model accuracy report."""
    return jsonify(accuracy_report)


@app.route('/api/history', methods=['GET'])
def get_history():
    """Get prediction history."""
    history = load_history()
    limit = request.args.get('limit', 50, type=int)
    return jsonify({
        'total': len(history),
        'predictions': history[-limit:][::-1]  # Most recent first
    })


@app.route('/api/sensor', methods=['POST'])
def receive_sensor_data():
    """Receive IoT sensor data from ESP32 and run ML prediction."""
    try:
        data = request.json
        
        water_level = float(data.get('water_level', 0))
        temperature = float(data.get('temperature', 0))
        humidity = float(data.get('humidity', 0))
        rain_detected = bool(data.get('rain_detected', False))
        rain_intensity = float(data.get('rain_intensity', 0))

        sensor_entry = {
            'water_level': water_level,
            'temperature': temperature,
            'humidity': humidity,
            'rain_detected': rain_detected,
            'rain_intensity': rain_intensity,
            'timestamp': datetime.datetime.now().isoformat(),
            'device_id': data.get('device_id', 'ESP32_001')
        }

        # ─── ML PREDICTION from sensor data ──────────────────
        # New v2.0 model uses 6 features that map directly to ESP32 sensors
        prediction_result = None
        if model is not None:
            try:
                # Direct mapping — ESP32 sensors → model features
                estimated_rainfall = (rain_intensity / 100.0) * 400  # scale 0-100% to 0-400mm
                cloud_coverage = min(8, (rain_intensity / 100.0) * 8)
                wind_speed = 5 + (rain_intensity / 100.0) * 20

                features = {
                    'Temperature': temperature,
                    'Relative_Humidity': humidity,
                    'Rainfall': estimated_rainfall,
                    'Wind_Speed': wind_speed,
                    'Cloud_Coverage': cloud_coverage,
                    'Water_Level': water_level
                }

                feature_array = np.array([[features[col] for col in FEATURE_COLUMNS]])

                prediction = int(model.predict(feature_array)[0])
                probability = float(model.predict_proba(feature_array)[0][1])
                risk_level = get_risk_level(probability)

                prediction_result = {
                    'prediction': prediction,
                    'probability': round(probability, 4),
                    'risk_level': risk_level,
                    'risk_color': get_risk_color(risk_level),
                    'flood': prediction == 1,
                    'features_used': features
                }

                sensor_entry['ml_prediction'] = prediction_result
                print(f"[ML] Sensor prediction: {risk_level} ({probability*100:.1f}%)")

            except Exception as ml_err:
                print(f"[WARN] ML prediction on sensor data failed: {ml_err}")
                sensor_entry['ml_prediction'] = None
        else:
            sensor_entry['ml_prediction'] = None

        # Save sensor data
        sensor_data = load_sensor_data()
        sensor_data.append(sensor_entry)
        # Keep last 1000 readings
        sensor_data = sensor_data[-1000:]
        save_sensor_data(sensor_data)

        # Alert based on ML prediction
        alert = False
        if prediction_result:
            alert = prediction_result['risk_level'] in ['HIGH', 'CRITICAL']
        else:
            # Fallback to threshold if model unavailable
            alert = water_level > 150 or rain_intensity > 70

        return jsonify({
            'status': 'received',
            'entry': sensor_entry,
            'prediction': prediction_result,
            'alert': alert,
            'message': f'[ML] {prediction_result["risk_level"]} risk ({prediction_result["probability"]*100:.1f}%)' if prediction_result else ('[ALERT] High risk detected!' if alert else '[OK] Normal conditions')
        })

    except Exception as e:
        return jsonify({'error': str(e)}), 400


@app.route('/api/sensor/latest', methods=['GET'])
def get_latest_sensor():
    """Get latest sensor readings."""
    sensor_data = load_sensor_data()
    limit = request.args.get('limit', 20, type=int)
    
    return jsonify({
        'total': len(sensor_data),
        'readings': sensor_data[-limit:][::-1]
    })


@app.route('/api/cities', methods=['GET'])
def get_cities():
    """Get list of monitored cities with coordinates."""
    city_list = []
    for name, info in CITIES.items():
        city_list.append({
            'name': name,
            'lat': info['lat'],
            'lon': info['lon'],
            'alt': info['alt']
        })
    return jsonify({'cities': city_list})


@app.route('/api/predict/weather', methods=['POST'])
def predict_from_weather():
    """Predict flood risk using live weather data."""
    if model is None:
        return jsonify({'error': 'Model not loaded'}), 500

    try:
        data = request.json
        city = data.get('city', 'Mumbai')
        
        # Fetch weather
        weather = fetch_weather(city)
        if not weather:
            return jsonify({'error': f'Could not fetch weather for {city}'}), 404

        # Estimate water level from rainfall
        estimated_water_level = min(200, (weather['rainfall'] / 800.0) * 150)

        features = {
            'Temperature': weather['temp_max'],
            'Relative_Humidity': weather['humidity'],
            'Rainfall': weather['rainfall'],
            'Wind_Speed': weather['wind_speed'],
            'Cloud_Coverage': weather['clouds'],
            'Water_Level': estimated_water_level
        }

        feature_array = np.array([[features[col] for col in FEATURE_COLUMNS]])
        
        prediction = int(model.predict(feature_array)[0])
        probability = float(model.predict_proba(feature_array)[0][1])
        risk_level = get_risk_level(probability)

        result = {
            'prediction': prediction,
            'probability': round(probability, 4),
            'risk_level': risk_level,
            'risk_color': get_risk_color(risk_level),
            'flood': prediction == 1,
            'city': city,
            'weather': weather,
            'features_used': features,
            'timestamp': datetime.datetime.now().isoformat(),
            'alert': risk_level in ['HIGH', 'CRITICAL']
        }

        # Save to history
        history = load_history()
        history.append(result)
        history = history[-500:]
        save_history(history)

        return jsonify(result)

    except Exception as e:
        return jsonify({'error': str(e)}), 400


# ─── RUN SERVER ──────────────────────────────────────────────
if __name__ == '__main__':
    print("\n[START] FloodSense AI Backend running at http://localhost:5000")
    print("[API] Documentation at http://localhost:5000/")
    app.run(host='0.0.0.0', port=5000, debug=True)
