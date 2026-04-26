import { useState, useEffect } from 'react'

export default function IoTScreen() {
  const [sensors, setSensors] = useState(null)
  const [loading, setLoading] = useState(false)

  useEffect(() => { loadSensors() }, [])

  const loadSensors = async () => {
    try {
      const r = await fetch('/api/sensor/latest?limit=10')
      const d = await r.json()
      setSensors(d.readings || [])
    } catch {}
  }

  const simulate = async () => {
    setLoading(true)
    const data = {
      device_id: 'ESP32_SIM',
      water_level: (Math.random() * 200).toFixed(1),
      temperature: (25 + Math.random() * 12).toFixed(1),
      humidity: (60 + Math.random() * 35).toFixed(1),
      rain_detected: Math.random() > 0.5,
      rain_intensity: (Math.random() * 80).toFixed(1),
    }
    await fetch('/api/sensor', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(data)
    })
    await loadSensors()
    setLoading(false)
  }

  const latest = sensors?.[0] || {}

  return (
    <div className="screen-scroll">
      <div className="iot-header">
        <h3 className="sec-title" style={{ margin: 0 }}>ESP32 Sensor Dashboard</h3>
        <div className="iot-status"><span className="dot green pulse" /> Live</div>
      </div>

      <div className="sensor-grid">
        <SensorCard icon="🌊" label="Water Level" value={`${latest.water_level?.toFixed(1) || 0} cm`}
          pct={Math.min((latest.water_level || 0) / 200 * 100, 100)} color="#00d4ff" />
        <SensorCard icon="🌧️" label="Rain Intensity" value={`${latest.rain_intensity?.toFixed(1) || 0} mm/h`}
          pct={Math.min((latest.rain_intensity || 0) / 100 * 100, 100)} color="#7c3aed" />
        <SensorCard icon="🌡️" label="Temperature" value={`${latest.temperature?.toFixed(1) || 0}°C`}
          pct={Math.min((latest.temperature || 0) / 50 * 100, 100)} color="#f59e0b" />
        <SensorCard icon="💧" label="Humidity" value={`${latest.humidity?.toFixed(1) || 0}%`}
          pct={Math.min(latest.humidity || 0, 100)} color="#10b981" />
      </div>

      <button className="btn btn-primary btn-full" onClick={simulate} disabled={loading} style={{ marginTop: 16 }}>
        {loading ? 'Simulating...' : '📡 Simulate Sensor Data'}
      </button>

      <h3 className="sec-title">ESP32 Code</h3>
      <div className="card code-card">
        <pre><code>{`#include <WiFi.h>
#include <HTTPClient.h>

const char* ssid = "YOUR_WIFI";
const char* pass = "YOUR_PASS";
const char* url = "http://YOUR_IP:5000/api/sensor";

void setup() {
  Serial.begin(115200);
  WiFi.begin(ssid, pass);
  while (WiFi.status() != WL_CONNECTED) delay(500);
}

void loop() {
  float waterLevel = analogRead(34) / 4095.0 * 200;
  float temp = analogRead(35) / 4095.0 * 50;
  float humidity = analogRead(32) / 4095.0 * 100;
  float rain = analogRead(33) / 4095.0 * 100;

  HTTPClient http;
  http.begin(url);
  http.addHeader("Content-Type", "application/json");
  String body = "{\\"water_level\\":" + String(waterLevel)
    + ",\\"temperature\\":" + String(temp)
    + ",\\"humidity\\":" + String(humidity)
    + ",\\"rain_intensity\\":" + String(rain)
    + ",\\"device_id\\":\\"ESP32_001\\"}";
  http.POST(body);
  http.end();
  delay(10000);
}`}</code></pre>
      </div>

      <h3 className="sec-title">Recent Readings</h3>
      {sensors && sensors.length > 0 ? (
        <div className="pred-list">
          {sensors.map((s, i) => (
            <div className="pred-item" key={i}>
              <div className="pred-badge low">📡</div>
              <div className="pred-info">
                <div className="pred-city">{s.device_id}</div>
                <div className="pred-time">W: {s.water_level?.toFixed(1)}cm | R: {s.rain_intensity?.toFixed(1)}mm | T: {s.temperature?.toFixed(1)}°C</div>
              </div>
              <div className="pred-time">{s.timestamp ? new Date(s.timestamp).toLocaleTimeString() : ''}</div>
            </div>
          ))}
        </div>
      ) : <div className="empty">No sensor data. Click simulate to generate.</div>}
    </div>
  )
}

function SensorCard({ icon, label, value, pct, color }) {
  return (
    <div className="sensor-card">
      <div className="sensor-icon">{icon}</div>
      <div className="sensor-val" style={{ color }}>{value}</div>
      <div className="sensor-lbl">{label}</div>
      <div className="sensor-bar-bg">
        <div className="sensor-bar" style={{ width: `${pct}%`, background: color }} />
      </div>
    </div>
  )
}
