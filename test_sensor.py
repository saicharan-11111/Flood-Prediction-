import requests

readings = [
    {"water_level": 50, "temperature": 28, "humidity": 60, "rain_detected": False, "rain_intensity": 10, "device_id": "ESP32_001"},
    {"water_level": 80, "temperature": 30, "humidity": 72, "rain_detected": True, "rain_intensity": 35, "device_id": "ESP32_001"},
    {"water_level": 110, "temperature": 31, "humidity": 80, "rain_detected": True, "rain_intensity": 55, "device_id": "ESP32_001"},
    {"water_level": 160, "temperature": 29, "humidity": 92, "rain_detected": True, "rain_intensity": 85, "device_id": "ESP32_001"},
    {"water_level": 140, "temperature": 30, "humidity": 88, "rain_detected": True, "rain_intensity": 72, "device_id": "ESP32_001"},
]

for i, r in enumerate(readings):
    resp = requests.post("http://localhost:5000/api/sensor", json=r)
    d = resp.json()
    p = d.get("prediction", {})
    risk = p.get("risk_level", "?")
    prob = p.get("probability", 0) * 100
    print("  Reading %d: WL=%.0fcm Rain=%.0f%% -> %s (%.1f%%)" % (i+1, r["water_level"], r["rain_intensity"], risk, prob))

print("Done! 5 test readings sent.")
