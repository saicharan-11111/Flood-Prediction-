# FloodSense AI — Project Context

## Overview
FloodSense AI is a complete AI + IoT flood prediction and early warning system that combines machine learning, real-time weather data, IoT sensor integration, and mobile/web interfaces to predict and alert users about flood risks.

---

## System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    FloodSense AI Architecture                    │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐       │
│  │  Weather API  │    │  IoT Sensors │    │   Dataset     │       │
│  │ OpenWeatherMap│    │   ESP32 +    │    │  Historical   │       │
│  │              │    │  HC-SR04     │    │  Flood Data   │       │
│  │              │    │  Rain Sensor │    │              │       │
│  │              │    │  DHT11       │    │              │       │
│  └──────┬───────┘    └──────┬───────┘    └──────┬───────┘       │
│         │                   │                   │                │
│         ▼                   ▼                   ▼                │
│  ┌─────────────────────────────────────────────────────┐        │
│  │              Flask Backend (Python)                   │        │
│  │                                                       │        │
│  │  ┌─────────────┐  ┌──────────────┐  ┌────────────┐  │        │
│  │  │ REST API     │  │  ML Model    │  │  Data      │  │        │
│  │  │ /predict     │  │  Random      │  │  Storage   │  │        │
│  │  │ /api/weather │  │  Forest      │  │  History   │  │        │
│  │  │ /api/sensor  │  │  Classifier  │  │  Sensors   │  │        │
│  │  │ /api/history │  │  (.pkl)      │  │  (.json)   │  │        │
│  │  └─────────────┘  └──────────────┘  └────────────┘  │        │
│  └──────────────────────┬──────────────────────────────┘        │
│                         │                                        │
│              ┌──────────┴──────────┐                             │
│              ▼                     ▼                              │
│  ┌──────────────────┐  ┌──────────────────┐                     │
│  │  Web Dashboard   │  │  Flutter Mobile   │                     │
│  │  (HTML/CSS/JS)   │  │  Application      │                     │
│  │                  │  │                   │                     │
│  │  • Dashboard     │  │  • Home Screen    │                     │
│  │  • Predict       │  │  • Predict Screen │                     │
│  │  • Map           │  │  • Map Screen     │                     │
│  │  • IoT Live      │  │  • IoT Live       │                     │
│  │  • History       │  │  • History Screen  │                     │
│  └──────────────────┘  └──────────────────┘                     │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## Project Structure

```
FloodPrediction/
├── context.md                    ← This file - project documentation
├── skills.md                     ← Technology & skills documentation
├── test_sensor.py                ← Test script to simulate ESP32 POST data
├── data/
│   ├── generate_dataset.py       ← Synthetic dataset generator
│   ├── flood_data.csv            ← Synthetic flood dataset
│   └── FloodPrediction.csv       ← Real historical flood dataset (20k+ rows)
├── ml/
│   ├── train_model.py            ← ML model training v2.0 (6 features)
│   ├── flood_model.pkl           ← Best trained model (Random Forest)
│   ├── scaler.pkl                ← StandardScaler for features
│   ├── label_encoder.pkl         ← LabelEncoder for station names
│   ├── accuracy_report.json      ← Model performance metrics
│   └── feature_importance.json   ← Feature importance rankings
├── backend/
│   ├── app.py                    ← Flask REST API server (ML inference on sensor data)
│   ├── requirements.txt          ← Python dependencies
│   ├── prediction_history.json   ← Stored prediction history
│   └── sensor_data.json          ← IoT sensor data storage
├── frontend/
│   ├── index.html                ← Web dashboard HTML (6-feature sliders)
│   ├── style.css                 ← Premium dark theme CSS
│   └── script.js                 ← Dashboard logic & charts
├── esp32/
│   ├── flood_sensor.ino          ← Full ESP32 code (SPIFFS buffering, SMS, retry)
│   └── esp32code.ino             ← Minimal ESP32 code (production deploy)
└── app/                          ← Flutter mobile application
    ├── pubspec.yaml              ← Flutter dependencies
    └── lib/
        ├── main.dart             ← App entry point & navigation
        ├── screens/
        │   ├── home_screen.dart       ← System overview
        │   ├── predict_screen.dart    ← Prediction interface
        │   ├── map_screen.dart        ← Flood risk map
        │   ├── iot_screen.dart        ← IoT sensor monitor
        │   └── history_screen.dart    ← Prediction history
        ├── widgets/
        │   ├── risk_gauge.dart        ← Animated risk gauge
        │   └── feature_input.dart     ← Feature slider input
        └── services/
            └── api_service.dart       ← Backend API client
```

---

## Dataset Information

### Source
Real historical flood data from `FloodPrediction.csv` — 20,544 rows from Bangladesh weather stations (1949–2010+).

### Model Features (6 simplified — v2.0)
These features map directly to ESP32 sensor readings:

| Feature | Type | Range | Sensor Source |
|---------|------|-------|---------------|
| Temperature | Float | 15-45 °C | DHT11 (Max_Temp from CSV) |
| Relative_Humidity | Float | 20-100% | DHT11 |
| Rainfall | Float | 0-800 mm | Rain sensor (intensity → estimated mm) |
| Wind_Speed | Float | 0-50 km/h | Derived from rain intensity |
| Cloud_Coverage | Float | 0-8 oktas | Derived from rain intensity |
| Water_Level | Float | 0-200 cm | HC-SR04 ultrasonic (synthesized in training) |
| **Flood?** | Binary | 0/1 | **Target variable** |

### Feature Importance (Random Forest v2.0)
| Feature | Importance |
|---------|------------|
| 📏 Water Level | **45.3%** |
| 🌧️ Rainfall | **32.4%** |
| ☁️ Cloud Coverage | 10.1% |
| 💧 Humidity | 7.0% |
| 🌡️ Temperature | 2.7% |
| 💨 Wind Speed | 2.5% |

### Stations in Dataset
Barisal, Bogra, Chittagong, Comilla, Cox's Bazar, Dhaka, Dinajpur, Faridpur, Hatiya, Ishurdi, Jessore, Khulna, Kutubdia, Madaripur, Maijdee Court, Mongla, Mymensingh, Patuakhali, Rajshahi, Rangamati, Rangpur, Sandwip, Satkhira, Sitakunda, Srimongal, Sylhet, Teknaf

---

## ML Model Details

### Training Pipeline (v2.0)
1. **Data Loading**: Read `FloodPrediction.csv` (20,544 rows)
2. **Preprocessing**: Clean target (fill NaN→0), remove duplicates, median impute
3. **Feature Engineering**: Synthesize `Water_Level` from rainfall+humidity; use `Max_Temp` as Temperature
4. **Feature Selection**: 6 features matching ESP32 sensors
5. **Scaling**: StandardScaler for Logistic Regression
6. **Split**: 80/20 train-test (stratified)
7. **Training**: 4 models compared (RF, XGBoost, Decision Tree, Logistic Regression)
8. **Evaluation**: Accuracy, Precision, Recall, F1, ROC-AUC, 5-fold CV

### Model Results
| Model | Accuracy | ROC-AUC | F1-Score |
|-------|----------|---------|----------|
| **Random Forest** | **96.64%** | **0.9928** | **0.9173** |
| XGBoost | 96.11% | 0.9914 | 0.9054 |
| Decision Tree | 95.64% | 0.9724 | 0.8936 |
| Logistic Regression | 93.82% | 0.9815 | 0.8420 |

### Feature Columns (Model Input — v2.0)
```python
['Temperature', 'Relative_Humidity', 'Rainfall',
 'Wind_Speed', 'Cloud_Coverage', 'Water_Level']
```

---

## API Endpoints

| Endpoint | Method | Description | Input | Output |
|----------|--------|-------------|-------|--------|
| `/` | GET | Health check | — | Status, endpoints |
| `/predict` | POST | Run prediction | JSON features | Probability, risk level |
| `/api/predict/weather` | POST | Predict from live weather | `{city}` | Prediction + weather |
| `/api/weather/<city>` | GET | Fetch weather | City name | Temperature, humidity, etc. |
| `/api/features` | GET | Feature info | — | Names, ranges, importance |
| `/api/stats` | GET | Model stats | — | Accuracy report |
| `/api/history` | GET | Prediction log | `?limit=N` | Past predictions |
| `/api/sensor` | POST | Receive sensor data + ML prediction | JSON sensor values | Prediction, risk, alert |
| `/api/sensor/latest` | GET | Latest sensor data | `?limit=N` | Recent readings + ML results |
| `/api/cities` | GET | City list | — | Cities with coordinates |

### Risk Levels
| Level | Probability | Color |
|-------|------------|-------|
| LOW | < 40% | #00e676 (Green) |
| MEDIUM | 40-60% | #ffd600 (Yellow) |
| HIGH | 60-80% | #ff9100 (Orange) |
| CRITICAL | > 80% | #ff1744 (Red) |

---

## IoT Hardware Setup

### Components
- **ESP32** — Microcontroller with WiFi
- **HC-SR04** — Ultrasonic sensor (water level)
- **Rain Sensor** — Analog rain detection
- **DHT11** — Temperature & humidity sensor

### Wiring
| ESP32 Pin | Sensor | Connection |
|-----------|--------|------------|
| GPIO 12 | Ultrasonic | TRIG |
| GPIO 14 | Ultrasonic | ECHO |
| GPIO 34 | Rain Sensor | Analog Out |
| GPIO 27 | DHT11 | DATA |
| 3.3V | All | VCC |
| GND | All | GND |

### ESP32 Code Versions
- **`flood_sensor.ino`** — Full-featured: SPIFFS buffering, SMS alerts (Fast2SMS), HTTP retry with backoff, structured logging, ML prediction parsing
- **`esp32code.ino`** — Minimal production code: reads sensors, sends HTTP POST, prints response (currently deployed)

### ESP32 Reliability Features (flood_sensor.ino)
- **SPIFFS Buffering**: Stores up to 50 readings locally when WiFi is down, flushes FIFO on reconnect
- **SMS Alerts**: Sends flood alerts via Fast2SMS API when HIGH/CRITICAL risk detected (5-min cooldown)
- **HTTP Retry**: 3 attempts with exponential backoff (2s, 4s) per send
- **Persistent Counters**: totalSent / totalBuffered survive reboots via NVS Preferences

### Data Flow
```
ESP32 Sensors → WiFi HTTP POST → Flask /api/sensor → ML Model Inference → Risk + Probability
                                                    ↓
                                              Store in sensor_data.json
                                                    ↓
                                              Frontend polls /api/sensor/latest → IoT Live Tab
```

---

## Setup Instructions

### 1. Python Backend
```bash
cd backend
pip install -r requirements.txt
```

### 2. Generate Dataset
```bash
cd data
python generate_dataset.py
```

### 3. Train Model
```bash
cd ml
python train_model.py
```

### 4. Run Backend
```bash
cd backend
set OWM_API_KEY=your_key_here
python app.py
```
Server runs at: http://localhost:5000

### 5. Web Dashboard
Open `frontend/index.html` in a browser (with backend running)

### 6. Flutter App
```bash
cd app
flutter pub get
flutter run
```

### 7. ESP32
1. Open `esp32/flood_sensor.ino` in Arduino IDE
2. Update WiFi credentials and server IP
3. Upload to ESP32

---

## Environment Variables
| Variable | Description | Required |
|----------|-------------|----------|
| `OWM_API_KEY` | OpenWeatherMap API key | For weather features |

---

## Dependencies

### Python
- Flask 3.0.0 — Web framework
- Flask-CORS 4.0.0 — Cross-origin support
- scikit-learn 1.3.2 — ML models
- pandas 2.1.4 — Data processing
- numpy 1.26.2 — Numerical computing
- joblib 1.3.2 — Model serialization
- requests 2.31.0 — HTTP client
- xgboost 2.0.3 — XGBoost classifier

### Flutter
- http — API communication
- fl_chart — Charts and graphs
- flutter_map — OpenStreetMap maps
- latlong2 — Coordinate handling
- provider — State management
- google_fonts — Typography
- flutter_local_notifications — Push notifications
- shared_preferences — Local storage

### ESP32 (Arduino)
- WiFi.h — WiFi connectivity
- HTTPClient.h — HTTP requests
- ArduinoJson — JSON handling
- DHT.h — DHT sensor library
- SPIFFS.h — Flash filesystem for buffering (flood_sensor.ino)
- Preferences.h — Persistent key-value storage (flood_sensor.ino)

---

## Changelog

### v2.0 (April 2026)
- **ML Model**: Retrained with 6 simplified features (was 12). Water_Level added as #1 predictor (45.3%)
- **Dataset**: Switched from synthetic data to real FloodPrediction.csv (20,544 rows)
- **Backend**: All endpoints updated for 6-feature model. Sensor endpoint now runs ML inference
- **Frontend**: Predict tab sliders reduced to 6. IoT tab shows ML prediction gauge + details
- **ESP32**: Added SPIFFS buffering, SMS alerts, HTTP retry. Created minimal esp32code.ino for production
- **Accuracy**: 96.64% (Random Forest), ROC-AUC 0.9928
