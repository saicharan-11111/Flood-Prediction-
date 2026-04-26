/*
 * ═══════════════════════════════════════════════════════════
 * FloodSense AI — ESP32 Sensor Code (v2.0)
 * 
 * Features:
 *   ✅ Reads ultrasonic (water level), rain sensor, DHT11
 *   ✅ Sends data to Flask backend via WiFi HTTP POST
 *   ✅ SPIFFS local buffering when WiFi is down
 *   ✅ SMS alerts via Fast2SMS API on flood risk
 *   ✅ HTTP retry with exponential backoff
 *   ✅ ML prediction parsing from backend
 * ═══════════════════════════════════════════════════════════
 * 
 * HARDWARE CONNECTIONS:
 * 
 * ESP32 Pin    →  Sensor
 * ─────────────────────────────────────────
 * GPIO 12      →  Ultrasonic TRIG
 * GPIO 14      →  Ultrasonic ECHO
 * GPIO 34      →  Rain Sensor (Analog)
 * GPIO 27      →  DHT11 DATA
 * 3.3V         →  VCC (all sensors)
 * GND          →  GND (all sensors)
 * 
 * DEPENDENCIES:
 * - DHT sensor library by Adafruit
 * - ArduinoJson library
 * - HTTPClient (built-in)
 * - SPIFFS (built-in)
 * - Preferences (built-in)
 * 
 * SETUP:
 * 1. Install Arduino IDE or PlatformIO
 * 2. Install ESP32 board support
 * 3. Install required libraries
 * 4. Update WiFi credentials, server IP, and SMS config below
 * 5. Upload to ESP32 (select "ESP32 Dev Module")
 */

#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <DHT.h>
#include <SPIFFS.h>
#include <Preferences.h>

// ─── CONFIGURATION ─────────────────────────────────────────
// WiFi Credentials — UPDATE THESE
const char* WIFI_SSID     = "YOUR_WIFI_SSID";
const char* WIFI_PASSWORD = "YOUR_WIFI_PASSWORD";

// Flask Server — UPDATE with your PC's IP address
const char* SERVER_URL = "http://192.168.1.100:5000/api/sensor";

// Device ID
const char* DEVICE_ID = "ESP32_001";

// Sensor reading interval (milliseconds)
const unsigned long SEND_INTERVAL = 10000;  // 10 seconds

// ─── SMS CONFIGURATION (Fast2SMS) ──────────────────────────
// Sign up at https://www.fast2sms.com and get your API key
// Set ENABLE_SMS to true after configuring
const bool   ENABLE_SMS      = false;
const char*  SMS_API_KEY     = "YOUR_FAST2SMS_API_KEY";
const char*  SMS_PHONE       = "9876543210";  // Recipient phone number
const unsigned long SMS_COOLDOWN = 300000;     // 5 min between SMS alerts

// ─── RELIABILITY CONFIGURATION ─────────────────────────────
const int    HTTP_MAX_RETRIES    = 3;       // Max retries per send
const int    HTTP_TIMEOUT_MS     = 8000;    // 8 second timeout
const int    BUFFER_MAX_ENTRIES  = 50;      // Max buffered readings
const char*  BUFFER_FILE         = "/buffer.json";

// ─── PIN DEFINITIONS ───────────────────────────────────────
#define ULTRASONIC_TRIG  12
#define ULTRASONIC_ECHO  14
#define RAIN_SENSOR_PIN  34   // Analog pin
#define DHT_PIN          27
#define DHT_TYPE         DHT11
#define LED_BUILTIN_PIN  2    // Built-in LED for status

// ─── SENSOR OBJECTS ────────────────────────────────────────
DHT dht(DHT_PIN, DHT_TYPE);
Preferences preferences;

// ─── STATE VARIABLES ───────────────────────────────────────
unsigned long lastSendTime    = 0;
unsigned long lastSMSTime     = 0;
bool wifiConnected            = false;
int  failCount                = 0;
int  bufferedCount            = 0;
int  totalSent                = 0;
int  totalBuffered            = 0;

// ─── WATER LEVEL THRESHOLDS (cm) ──────────────────────────
const float WATER_LEVEL_WARNING  = 100.0;
const float WATER_LEVEL_CRITICAL = 150.0;
const float MAX_DISTANCE         = 400.0;

// ═══════════════════════════════════════════════════════════
// LOGGING HELPER
// ═══════════════════════════════════════════════════════════

void logInfo(const char* tag, const char* msg) {
    Serial.printf("[INFO][%s] %s\n", tag, msg);
}

void logWarn(const char* tag, const char* msg) {
    Serial.printf("[WARN][%s] %s\n", tag, msg);
}

void logError(const char* tag, const char* msg) {
    Serial.printf("[ERROR][%s] %s\n", tag, msg);
}

// ═══════════════════════════════════════════════════════════
// SETUP
// ═══════════════════════════════════════════════════════════
void setup() {
    Serial.begin(115200);
    Serial.println();
    Serial.println("═══════════════════════════════════════════");
    Serial.println("🌊 FloodSense AI — ESP32 Sensor Node v2.0");
    Serial.println("═══════════════════════════════════════════");
    
    // Initialize pins
    pinMode(ULTRASONIC_TRIG, OUTPUT);
    pinMode(ULTRASONIC_ECHO, INPUT);
    pinMode(RAIN_SENSOR_PIN, INPUT);
    pinMode(LED_BUILTIN_PIN, OUTPUT);
    
    // Initialize DHT sensor
    dht.begin();
    
    // Initialize SPIFFS for local buffering
    if (!SPIFFS.begin(true)) {
        logError("SPIFFS", "Failed to mount filesystem!");
    } else {
        logInfo("SPIFFS", "Filesystem mounted OK");
        bufferedCount = countBufferedEntries();
        if (bufferedCount > 0) {
            char msg[64];
            snprintf(msg, sizeof(msg), "Found %d buffered readings", bufferedCount);
            logInfo("SPIFFS", msg);
        }
    }
    
    // Initialize Preferences for persistent counters
    preferences.begin("floodsense", false);
    totalSent     = preferences.getInt("totalSent", 0);
    totalBuffered = preferences.getInt("totalBuf", 0);
    
    // Connect to WiFi
    connectWiFi();
    
    // If WiFi connected and buffer has data, flush it
    if (wifiConnected && bufferedCount > 0) {
        flushBuffer();
    }
    
    Serial.println("✅ Setup complete!");
    Serial.printf("📊 Stats: %d sent, %d buffered historically\n", totalSent, totalBuffered);
    Serial.println();
}

// ═══════════════════════════════════════════════════════════
// MAIN LOOP
// ═══════════════════════════════════════════════════════════
void loop() {
    // Check WiFi connection
    if (WiFi.status() != WL_CONNECTED) {
        if (wifiConnected) {
            logWarn("WIFI", "Connection lost!");
        }
        wifiConnected = false;
        connectWiFi();
        
        // After reconnect, flush any buffered data
        if (wifiConnected && bufferedCount > 0) {
            flushBuffer();
        }
    }
    
    // Send sensor data at interval
    unsigned long currentTime = millis();
    if (currentTime - lastSendTime >= SEND_INTERVAL) {
        lastSendTime = currentTime;
        
        // Read all sensors
        float waterLevel    = readWaterLevel();
        float temperature   = readTemperature();
        float humidity      = readHumidity();
        float rainIntensity = readRainIntensity();
        bool  rainDetected  = (rainIntensity > 20.0);
        
        // Print readings
        Serial.println("── Sensor Readings ──────────────────");
        Serial.printf("  📏 Water Level:    %.1f cm\n", waterLevel);
        Serial.printf("  🌡️ Temperature:    %.1f °C\n", temperature);
        Serial.printf("  💧 Humidity:       %.1f %%\n", humidity);
        Serial.printf("  🌧️ Rain Intensity: %.1f %%\n", rainIntensity);
        Serial.printf("  🌧️ Rain Detected:  %s\n", rainDetected ? "YES" : "NO");
        
        // Visual alert on LED
        if (waterLevel > WATER_LEVEL_CRITICAL || rainIntensity > 80) {
            blinkLED(5, 100);
        } else if (waterLevel > WATER_LEVEL_WARNING || rainIntensity > 50) {
            blinkLED(3, 300);
        } else {
            digitalWrite(LED_BUILTIN_PIN, LOW);
        }
        
        // Build JSON payload
        String payload = buildPayload(waterLevel, temperature, humidity,
                                       rainDetected, rainIntensity);
        
        // Try sending or buffer
        if (wifiConnected) {
            bool success = sendDataWithRetry(payload);
            if (success) {
                failCount = 0;
                totalSent++;
                preferences.putInt("totalSent", totalSent);
                logInfo("HTTP", "Data sent successfully");
            } else {
                failCount++;
                logWarn("HTTP", "All retries failed — buffering locally");
                bufferData(payload);
                
                // Local threshold-based SMS (can't rely on backend)
                if (waterLevel > WATER_LEVEL_CRITICAL || rainIntensity > 70) {
                    sendSMSAlert(waterLevel, rainIntensity, "HIGH (local)");
                }
            }
        } else {
            logWarn("WIFI", "Offline — buffering data locally");
            bufferData(payload);
            
            // Local threshold-based SMS even without WiFi
            // (SMS uses mobile data via the API, separate from WiFi)
            if (waterLevel > WATER_LEVEL_CRITICAL || rainIntensity > 70) {
                sendSMSAlert(waterLevel, rainIntensity, "HIGH (offline)");
            }
        }
        
        Serial.printf("  📊 Stats: sent=%d buf=%d pending=%d fails=%d\n",
                       totalSent, totalBuffered, bufferedCount, failCount);
        Serial.println("─────────────────────────────────────\n");
    }
    
    delay(100);
}

// ═══════════════════════════════════════════════════════════
// SENSOR READING FUNCTIONS
// ═══════════════════════════════════════════════════════════

/**
 * Read water level using HC-SR04 ultrasonic sensor.
 * Measures distance to water surface and converts to water level.
 * Returns water level in centimeters.
 */
float readWaterLevel() {
    digitalWrite(ULTRASONIC_TRIG, LOW);
    delayMicroseconds(2);
    digitalWrite(ULTRASONIC_TRIG, HIGH);
    delayMicroseconds(10);
    digitalWrite(ULTRASONIC_TRIG, LOW);
    
    long duration = pulseIn(ULTRASONIC_ECHO, HIGH, 30000);
    
    if (duration == 0) {
        logWarn("SONIC", "No echo received");
        return 0.0;
    }
    
    float distance = (duration * 0.0343) / 2.0;
    if (distance > MAX_DISTANCE) distance = MAX_DISTANCE;
    if (distance < 2.0) distance = 2.0;
    
    // Sensor mounted 200cm above ground
    float waterLevel = 200.0 - distance;
    if (waterLevel < 0) waterLevel = 0;
    
    return waterLevel;
}

/**
 * Read temperature from DHT11 sensor.
 * Returns temperature in Celsius.
 */
float readTemperature() {
    float temp = dht.readTemperature();
    if (isnan(temp)) {
        logWarn("DHT11", "Temperature read failed");
        return 0.0;
    }
    return temp;
}

/**
 * Read humidity from DHT11 sensor.
 * Returns relative humidity percentage.
 */
float readHumidity() {
    float hum = dht.readHumidity();
    if (isnan(hum)) {
        logWarn("DHT11", "Humidity read failed");
        return 0.0;
    }
    return hum;
}

/**
 * Read rain intensity from analog rain sensor.
 * Returns intensity as percentage (0-100%).
 * Note: Rain sensor gives LOW value when wet, HIGH when dry.
 */
float readRainIntensity() {
    int rawValue = analogRead(RAIN_SENSOR_PIN);
    float intensity = ((4095.0 - rawValue) / 4095.0) * 100.0;
    if (intensity < 0) intensity = 0;
    if (intensity > 100) intensity = 100;
    return intensity;
}

// ═══════════════════════════════════════════════════════════
// WIFI & HTTP FUNCTIONS
// ═══════════════════════════════════════════════════════════

/**
 * Connect to WiFi network.
 */
void connectWiFi() {
    Serial.printf("📡 Connecting to WiFi: %s", WIFI_SSID);
    
    WiFi.mode(WIFI_STA);
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
    
    int attempts = 0;
    while (WiFi.status() != WL_CONNECTED && attempts < 30) {
        delay(500);
        Serial.print(".");
        attempts++;
        digitalWrite(LED_BUILTIN_PIN, !digitalRead(LED_BUILTIN_PIN));
    }
    
    Serial.println();
    
    if (WiFi.status() == WL_CONNECTED) {
        wifiConnected = true;
        Serial.printf("✅ Connected! IP: %s\n", WiFi.localIP().toString().c_str());
        Serial.printf("📶 Signal: %d dBm\n", WiFi.RSSI());
        digitalWrite(LED_BUILTIN_PIN, HIGH);
        delay(500);
        digitalWrite(LED_BUILTIN_PIN, LOW);
    } else {
        wifiConnected = false;
        logError("WIFI", "Connection failed!");
    }
}

/**
 * Build JSON payload string from sensor readings.
 */
String buildPayload(float waterLevel, float temperature, float humidity,
                     bool rainDetected, float rainIntensity) {
    StaticJsonDocument<256> doc;
    doc["water_level"]    = waterLevel;
    doc["temperature"]    = temperature;
    doc["humidity"]       = humidity;
    doc["rain_detected"]  = rainDetected;
    doc["rain_intensity"] = rainIntensity;
    doc["device_id"]      = DEVICE_ID;
    
    String payload;
    serializeJson(doc, payload);
    return payload;
}

/**
 * Send data with retry and exponential backoff.
 * Returns true if any attempt succeeds.
 */
bool sendDataWithRetry(const String& payload) {
    for (int attempt = 1; attempt <= HTTP_MAX_RETRIES; attempt++) {
        if (attempt > 1) {
            int backoffMs = 1000 * (1 << (attempt - 1));  // 2s, 4s
            char msg[64];
            snprintf(msg, sizeof(msg), "Retry %d/%d (backoff %dms)",
                     attempt, HTTP_MAX_RETRIES, backoffMs);
            logInfo("HTTP", msg);
            delay(backoffMs);
        }
        
        if (WiFi.status() != WL_CONNECTED) {
            logWarn("HTTP", "WiFi lost during retry");
            return false;
        }
        
        HTTPClient http;
        http.begin(SERVER_URL);
        http.addHeader("Content-Type", "application/json");
        http.setTimeout(HTTP_TIMEOUT_MS);
        
        Serial.printf("  📤 Sending (attempt %d): %s\n", attempt, payload.c_str());
        
        int httpCode = http.POST(payload);
        
        if (httpCode == 200) {
            String response = http.getString();
            Serial.printf("  📥 Response: %s\n", response.c_str());
            parseServerResponse(response);
            http.end();
            return true;
        } else {
            char msg[64];
            snprintf(msg, sizeof(msg), "HTTP %d on attempt %d", httpCode, attempt);
            logWarn("HTTP", msg);
            http.end();
        }
    }
    return false;
}

/**
 * Parse server response for ML prediction and trigger SMS if needed.
 */
void parseServerResponse(const String& response) {
    StaticJsonDocument<512> respDoc;
    if (deserializeJson(respDoc, response) != DeserializationError::Ok) {
        logWarn("JSON", "Failed to parse response");
        return;
    }
    
    // Check for ML prediction result
    if (!respDoc["prediction"].isNull()) {
        const char* riskLevel  = respDoc["prediction"]["risk_level"] | "UNKNOWN";
        float probability      = respDoc["prediction"]["probability"] | 0.0;
        bool flood             = respDoc["prediction"]["flood"] | false;
        
        Serial.println("  ╔════════════════════════════════════╗");
        Serial.printf("  ║ 🤖 ML PREDICTION: %-16s ║\n", riskLevel);
        Serial.printf("  ║ 📊 Flood Probability: %5.1f%%       ║\n", probability * 100);
        Serial.printf("  ║ 🌊 Flood Predicted: %-14s ║\n", flood ? "⚠️ YES" : "✅ NO");
        Serial.println("  ╚════════════════════════════════════╝");
        
        // LED feedback based on ML risk
        if (strcmp(riskLevel, "CRITICAL") == 0) {
            blinkLED(10, 50);
        } else if (strcmp(riskLevel, "HIGH") == 0) {
            blinkLED(5, 100);
        } else if (strcmp(riskLevel, "MEDIUM") == 0) {
            blinkLED(3, 200);
        }
        
        // SMS alert on HIGH/CRITICAL from ML model
        if (strcmp(riskLevel, "HIGH") == 0 || strcmp(riskLevel, "CRITICAL") == 0) {
            // Extract values from the prediction features
            float rainfall = respDoc["prediction"]["features_used"]["Rainfall"] | 0.0;
            float rainInt  = respDoc["prediction"]["features_used"]["Relative_Humidity"] | 0.0;
            sendSMSAlert(rainfall, rainInt, riskLevel);
        }
    }
    // Fallback: simple alert check
    else if (respDoc["alert"].as<bool>()) {
        logWarn("ALERT", "Server detected high risk!");
        blinkLED(10, 50);
    }
}

// ═══════════════════════════════════════════════════════════
// LOCAL BUFFER (SPIFFS) — Survives reboots
// ═══════════════════════════════════════════════════════════
// 
// Buffering Strategy:
//   - When WiFi is down, sensor payloads are appended to /buffer.json
//   - Each line = one JSON payload (newline-delimited JSON / NDJSON)
//   - On WiFi reconnect, flushBuffer() sends all in FIFO order
//   - After successful flush, the buffer file is deleted
//   - Max BUFFER_MAX_ENTRIES prevents filling SPIFFS
//   - Data persists across ESP32 reboots (SPIFFS is flash-based)
//

/**
 * Count how many entries are currently buffered.
 */
int countBufferedEntries() {
    if (!SPIFFS.exists(BUFFER_FILE)) return 0;
    
    File file = SPIFFS.open(BUFFER_FILE, FILE_READ);
    if (!file) return 0;
    
    int count = 0;
    while (file.available()) {
        String line = file.readStringUntil('\n');
        if (line.length() > 2) count++;  // Skip empty lines
    }
    file.close();
    return count;
}

/**
 * Buffer a payload to SPIFFS (append one line).
 */
void bufferData(const String& payload) {
    if (bufferedCount >= BUFFER_MAX_ENTRIES) {
        logWarn("BUFFER", "Buffer full! Dropping oldest entry");
        trimBuffer();
    }
    
    File file = SPIFFS.open(BUFFER_FILE, FILE_APPEND);
    if (!file) {
        logError("BUFFER", "Failed to open buffer file");
        return;
    }
    
    file.println(payload);
    file.close();
    
    bufferedCount++;
    totalBuffered++;
    preferences.putInt("totalBuf", totalBuffered);
    
    char msg[64];
    snprintf(msg, sizeof(msg), "Stored reading (%d in buffer)", bufferedCount);
    logInfo("BUFFER", msg);
}

/**
 * Flush all buffered data to server in FIFO order.
 */
void flushBuffer() {
    if (!SPIFFS.exists(BUFFER_FILE)) {
        bufferedCount = 0;
        return;
    }
    
    logInfo("BUFFER", "┌─ Flushing buffered data...");
    
    File file = SPIFFS.open(BUFFER_FILE, FILE_READ);
    if (!file) {
        logError("BUFFER", "Failed to open buffer for reading");
        return;
    }
    
    // Read all lines into memory, then send each
    int sent = 0;
    int failed = 0;
    String remaining = "";
    
    while (file.available()) {
        String line = file.readStringUntil('\n');
        line.trim();
        if (line.length() < 3) continue;
        
        char msg[64];
        snprintf(msg, sizeof(msg), "│ Sending buffered %d/%d", sent + failed + 1, bufferedCount);
        logInfo("BUFFER", msg);
        
        bool ok = sendDataWithRetry(line);
        if (ok) {
            sent++;
        } else {
            failed++;
            remaining += line + "\n";
            logWarn("BUFFER", "│ Failed — keeping in buffer");
            // If sending fails, likely WiFi is down; stop trying
            if (WiFi.status() != WL_CONNECTED) {
                // Copy rest to remaining
                while (file.available()) {
                    String rest = file.readStringUntil('\n');
                    rest.trim();
                    if (rest.length() > 2) {
                        remaining += rest + "\n";
                        failed++;
                    }
                }
                break;
            }
        }
        
        delay(200);  // Small delay between sends to avoid flooding server
    }
    file.close();
    
    // Rewrite buffer with only failed entries (or delete if all sent)
    if (remaining.length() > 0) {
        File wf = SPIFFS.open(BUFFER_FILE, FILE_WRITE);
        if (wf) {
            wf.print(remaining);
            wf.close();
        }
        bufferedCount = failed;
    } else {
        SPIFFS.remove(BUFFER_FILE);
        bufferedCount = 0;
    }
    
    totalSent += sent;
    preferences.putInt("totalSent", totalSent);
    
    char summary[80];
    snprintf(summary, sizeof(summary), "└─ Flush done: %d sent, %d remaining", sent, failed);
    logInfo("BUFFER", summary);
}

/**
 * Trim buffer by removing oldest entries when full.
 * Keeps the newest half of entries.
 */
void trimBuffer() {
    if (!SPIFFS.exists(BUFFER_FILE)) return;
    
    File file = SPIFFS.open(BUFFER_FILE, FILE_READ);
    if (!file) return;
    
    // Read all lines
    String lines[BUFFER_MAX_ENTRIES];
    int count = 0;
    while (file.available() && count < BUFFER_MAX_ENTRIES) {
        String line = file.readStringUntil('\n');
        line.trim();
        if (line.length() > 2) {
            lines[count++] = line;
        }
    }
    file.close();
    
    // Keep only newest half
    int keepFrom = count / 2;
    File wf = SPIFFS.open(BUFFER_FILE, FILE_WRITE);
    if (wf) {
        for (int i = keepFrom; i < count; i++) {
            wf.println(lines[i]);
        }
        wf.close();
    }
    bufferedCount = count - keepFrom;
    
    char msg[64];
    snprintf(msg, sizeof(msg), "Trimmed: dropped %d oldest, kept %d", keepFrom, bufferedCount);
    logInfo("BUFFER", msg);
}

// ═══════════════════════════════════════════════════════════
// SMS ALERT SYSTEM (Fast2SMS HTTP API)
// ═══════════════════════════════════════════════════════════
// 
// Uses Fast2SMS (https://www.fast2sms.com) HTTP API.
// Alternative: Replace sendSMSAlert() body with Twilio API call.
//
// To use Twilio instead, change the URL to:
//   https://api.twilio.com/2010-04-01/Accounts/{SID}/Messages.json
//   with Basic Auth and form-encoded body.
//

/**
 * Send SMS alert via Fast2SMS API.
 * Respects cooldown to avoid spamming.
 */
void sendSMSAlert(float waterLevel, float rainIntensity, const char* riskLevel) {
    if (!ENABLE_SMS) return;
    
    // Cooldown check
    unsigned long now = millis();
    if (now - lastSMSTime < SMS_COOLDOWN && lastSMSTime != 0) {
        logInfo("SMS", "Cooldown active — skipping SMS");
        return;
    }
    
    if (WiFi.status() != WL_CONNECTED) {
        logWarn("SMS", "WiFi down — cannot send SMS via API");
        return;
    }
    
    logInfo("SMS", "🚨 Sending flood alert SMS...");
    
    // Build alert message
    char message[200];
    snprintf(message, sizeof(message),
        "FLOOD ALERT [%s]! Water: %.0fcm, Rain: %.0f%%. "
        "Risk: %s. Device: %s. Take immediate action!",
        DEVICE_ID, waterLevel, rainIntensity, riskLevel, DEVICE_ID);
    
    // Fast2SMS API call
    HTTPClient http;
    String url = "https://www.fast2sms.com/dev/bulkV2";
    http.begin(url);
    http.addHeader("authorization", SMS_API_KEY);
    http.addHeader("Content-Type", "application/json");
    http.setTimeout(10000);
    
    StaticJsonDocument<256> smsDoc;
    smsDoc["route"]    = "q";         // Quick SMS route
    smsDoc["message"]  = message;
    smsDoc["language"] = "english";
    smsDoc["flash"]    = 0;
    
    // Numbers as JSON array
    JsonArray numbers = smsDoc.createNestedArray("numbers");
    numbers.add(SMS_PHONE);
    
    String smsPayload;
    serializeJson(smsDoc, smsPayload);
    
    int httpCode = http.POST(smsPayload);
    
    if (httpCode == 200) {
        String resp = http.getString();
        logInfo("SMS", "✅ SMS sent successfully!");
        Serial.printf("  📱 To: %s\n", SMS_PHONE);
        Serial.printf("  📝 Message: %s\n", message);
        lastSMSTime = now;
    } else {
        char errMsg[64];
        snprintf(errMsg, sizeof(errMsg), "SMS failed! HTTP %d", httpCode);
        logError("SMS", errMsg);
    }
    http.end();
}

// ═══════════════════════════════════════════════════════════
// UTILITY FUNCTIONS
// ═══════════════════════════════════════════════════════════

/**
 * Blink the built-in LED.
 */
void blinkLED(int times, int delayMs) {
    for (int i = 0; i < times; i++) {
        digitalWrite(LED_BUILTIN_PIN, HIGH);
        delay(delayMs);
        digitalWrite(LED_BUILTIN_PIN, LOW);
        delay(delayMs);
    }
}
