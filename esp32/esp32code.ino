#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <DHT.h>
#include <SPIFFS.h>

// ─── YOUR CONFIG ─────────────────────────
const char* WIFI_SSID     = "iQOO Neo7";
const char* WIFI_PASSWORD = "Benny123";

const char* SERVER_URL = "http://10.149.235.173:5000/api/sensor";
#define DHTPIN 27
#define DHTTYPE DHT11
#define RAIN_PIN 34
#define TRIG 12
#define ECHO 14

DHT dht(DHTPIN, DHTTYPE);

unsigned long lastSend = 0;

// ─── SETUP ───────────────────────────────
void setup() {
  Serial.begin(115200);

  pinMode(TRIG, OUTPUT);
  pinMode(ECHO, INPUT);

  dht.begin();

  if (!SPIFFS.begin(true)) {
    Serial.println("SPIFFS failed");
  }

  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Connecting to WiFi");

  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }

  Serial.println("\nConnected!");
  Serial.println(WiFi.localIP());
}

// ─── LOOP ────────────────────────────────
void loop() {

  if (millis() - lastSend > 5000) {
    lastSend = millis();

    float temp = dht.readTemperature();
    float hum  = dht.readHumidity();
    int rainRaw = analogRead(RAIN_PIN);
    float rain = ((4095.0 - rainRaw) / 4095.0) * 100.0;

    // Ultrasonic
    digitalWrite(TRIG, LOW);
    delayMicroseconds(2);
    digitalWrite(TRIG, HIGH);
    delayMicroseconds(10);
    digitalWrite(TRIG, LOW);

    long duration = pulseIn(ECHO, HIGH);
    float distance = duration * 0.034 / 2;
    float waterLevel = 200 - distance;

Serial.println("---- DATA ----");
Serial.printf("temp: %.1f\n", temp);
Serial.printf("humidity: %.1f\n", hum);
Serial.printf("rain: %.1f\n", rain);
Serial.printf("waterlevel: %.1f\n", waterLevel);

    if (WiFi.status() == WL_CONNECTED) {

      HTTPClient http;
      http.begin(SERVER_URL);
      http.addHeader("Content-Type", "application/json");

      StaticJsonDocument<200> doc;
      doc["water_level"] = waterLevel;
      doc["temperature"] = temp;
      doc["humidity"] = hum;
      doc["rain_intensity"] = rain;
      doc["rain_detected"] = rain > 20;

      String payload;
      serializeJson(doc, payload);

      int code = http.POST(payload);

      if (code > 0) {
        String response = http.getString();
        Serial.println("Response:");
        Serial.println(response);
      } else {
        Serial.println("HTTP Error");
      }

      http.end();

    } else {
      Serial.println("WiFi not connected");
    }
  }
}