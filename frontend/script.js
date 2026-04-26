/* ═══════════════════════════════════════════════════════════
   FloodSense AI — Dashboard JavaScript
   Handles API communication, UI state, charts, and maps
   ═══════════════════════════════════════════════════════════ */

// ─── Configuration ──────────────────────────────────────────
const API_BASE = 'http://localhost:5000';
let floodMap = null;
let sensorRefreshInterval = null;

// ─── Navigation ─────────────────────────────────────────────
document.querySelectorAll('.nav-link').forEach(link => {
    link.addEventListener('click', (e) => {
        e.preventDefault();
        const section = link.dataset.section;
        switchSection(section);
    });
});

function switchSection(sectionId) {
    document.querySelectorAll('.section').forEach(s => s.classList.remove('active'));
    document.querySelectorAll('.nav-link').forEach(l => l.classList.remove('active'));
    
    document.getElementById(sectionId)?.classList.add('active');
    document.querySelector(`.nav-link[data-section="${sectionId}"]`)?.classList.add('active');
    
    // Initialize map when switching to map section
    if (sectionId === 'map' && !floodMap) {
        setTimeout(initMap, 100);
    }
    
    // Start sensor polling when on IoT tab
    if (sectionId === 'iot') {
        startSensorPolling();
    } else {
        stopSensorPolling();
    }
}

// ─── API Helper ─────────────────────────────────────────────
async function apiCall(endpoint, options = {}) {
    try {
        const response = await fetch(`${API_BASE}${endpoint}`, {
            headers: { 'Content-Type': 'application/json' },
            ...options
        });
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        return await response.json();
    } catch (error) {
        console.error(`API Error (${endpoint}):`, error);
        return null;
    }
}

// ─── Connection Check ───────────────────────────────────────
async function checkConnection() {
    const data = await apiCall('/');
    const dot = document.getElementById('statusDot');
    const text = document.getElementById('statusText');
    
    if (data && data.status === 'online') {
        dot.classList.add('online');
        text.textContent = 'Connected';
        loadDashboard();
    } else {
        dot.classList.remove('online');
        text.textContent = 'Offline — Start backend';
    }
}

// ─── Dashboard ──────────────────────────────────────────────
async function loadDashboard() {
    // Load model stats
    const stats = await apiCall('/api/stats');
    if (stats && stats.results) {
        const best = stats.best_model;
        const bestResult = stats.results[best];
        
        document.getElementById('modelAccuracy').textContent = 
            `${(bestResult.accuracy * 100).toFixed(1)}%`;
        document.getElementById('modelROC').textContent = 
            bestResult.roc_auc.toFixed(4);
    }
    
    // Load feature importance
    const features = await apiCall('/api/features');
    if (features && features.feature_importance) {
        renderFeatureChart(features.feature_importance);
    }
    
    // Load history for recent feed
    const history = await apiCall('/api/history?limit=10');
    if (history) {
        document.getElementById('totalPredictions').textContent = history.total;
        renderRecentList(history.predictions);
        
        // Count alerts
        const alerts = history.predictions.filter(p => p.alert).length;
        document.getElementById('activeAlerts').textContent = alerts;
    }
}

function renderFeatureChart(importance) {
    const container = document.getElementById('featureChart');
    const maxVal = Math.max(...Object.values(importance));
    
    container.innerHTML = Object.entries(importance).map(([name, value]) => {
        const pct = (value / maxVal * 100).toFixed(1);
        return `
            <div class="feature-bar">
                <span class="feature-name">${formatFeatureName(name)}</span>
                <div class="feature-bar-track">
                    <div class="feature-bar-fill" style="width: 0%" data-width="${pct}%"></div>
                </div>
                <span class="feature-bar-value">${(value * 100).toFixed(1)}%</span>
            </div>
        `;
    }).join('');
    
    // Animate bars
    requestAnimationFrame(() => {
        container.querySelectorAll('.feature-bar-fill').forEach(bar => {
            bar.style.width = bar.dataset.width;
        });
    });
}

function formatFeatureName(name) {
    const names = {
        'Rainfall': '🌧️ Rainfall',
        'Relative_Humidity': '💧 Humidity',
        'Cloud_Coverage': '☁️ Clouds',
        'Wind_Speed': '💨 Wind Speed',
        'Temperature': '🌡️ Temperature',
        'Water_Level': '📏 Water Level'
    };
    return names[name] || name;
}

function renderRecentList(predictions) {
    const container = document.getElementById('recentList');
    
    if (!predictions || predictions.length === 0) {
        container.innerHTML = '<div class="empty-state">No predictions yet</div>';
        return;
    }
    
    container.innerHTML = predictions.map(p => {
        const time = new Date(p.timestamp).toLocaleTimeString();
        return `
            <div class="recent-item">
                <div class="recent-item-left">
                    <span class="recent-city">${p.city}</span>
                    <span class="recent-time">${time}</span>
                </div>
                <span class="risk-badge risk-${p.risk_level}">${p.risk_level} · ${(p.probability * 100).toFixed(0)}%</span>
            </div>
        `;
    }).join('');
}

// ─── Slider Updates ─────────────────────────────────────────
function updateSlider(id, unit) {
    const val = document.getElementById(id).value;
    document.getElementById(id + 'Val').textContent = val + unit;
}

// ─── Weather Fetch ──────────────────────────────────────────
async function fetchWeather() {
    const city = document.getElementById('citySelect').value;
    const btn = document.getElementById('fetchWeatherBtn');
    
    btn.innerHTML = '<span class="spinner"></span> Fetching...';
    btn.disabled = true;
    
    const weather = await apiCall(`/api/weather/${city}`);
    
    if (weather && !weather.error) {
        document.getElementById('temperature').value = Math.min(45, Math.round(weather.temp_max));
        document.getElementById('humidity').value = Math.min(100, Math.round(weather.humidity));
        document.getElementById('rainfall').value = Math.min(800, Math.round(weather.rainfall));
        document.getElementById('windSpeed').value = Math.min(50, Math.round(weather.wind_speed));
        document.getElementById('cloudCoverage').value = Math.min(8, Math.round(weather.clouds));
        document.getElementById('waterLevel').value = Math.min(200, Math.round((weather.rainfall / 800) * 150));
        
        // Update displayed values
        ['temperature:°C', 'humidity:%', 'rainfall: mm',
         'windSpeed: km/h', 'cloudCoverage: oktas', 'waterLevel: cm'].forEach(s => {
            const [id, unit] = s.split(':');
            updateSlider(id, unit);
        });
        
        btn.innerHTML = '✅ Weather Loaded';
    } else {
        btn.innerHTML = '❌ API Error';
    }
    
    setTimeout(() => {
        btn.innerHTML = '🌤️ Fetch Weather';
        btn.disabled = false;
    }, 2000);
}

// ─── Prediction ─────────────────────────────────────────────
async function runPrediction() {
    const btn = document.getElementById('predictBtn');
    btn.innerHTML = '<span class="spinner"></span> Predicting...';
    btn.disabled = true;
    
    const payload = {
        city: document.getElementById('citySelect').value,
        temperature: parseFloat(document.getElementById('temperature').value),
        humidity: parseFloat(document.getElementById('humidity').value),
        rainfall: parseFloat(document.getElementById('rainfall').value),
        wind_speed: parseFloat(document.getElementById('windSpeed').value),
        cloud_coverage: parseFloat(document.getElementById('cloudCoverage').value),
        water_level: parseFloat(document.getElementById('waterLevel').value)
    };
    
    const result = await apiCall('/predict', {
        method: 'POST',
        body: JSON.stringify(payload)
    });
    
    btn.innerHTML = '<span class="btn-icon">🔮</span> Run Prediction';
    btn.disabled = false;
    
    if (result) {
        renderResult(result);
        
        // Show alert for high risk
        if (result.alert) {
            showAlert(result);
        }
        
        // Refresh dashboard data
        loadDashboard();
    } else {
        document.getElementById('resultContent').innerHTML = `
            <div class="empty-state">
                <div class="empty-icon">❌</div>
                <p>Prediction failed. Check backend connection.</p>
            </div>
        `;
    }
}

function renderResult(result) {
    const pct = (result.probability * 100).toFixed(1);
    const circumference = 2 * Math.PI * 80;
    const offset = circumference - (result.probability * circumference);
    
    const riskColors = {
        'LOW': '#10b981',
        'MEDIUM': '#f59e0b',
        'HIGH': '#f97316',
        'CRITICAL': '#ef4444'
    };
    const color = riskColors[result.risk_level] || '#3b82f6';
    
    document.getElementById('resultContent').innerHTML = `
        <div class="risk-gauge">
            <svg viewBox="0 0 180 180">
                <circle class="gauge-bg" cx="90" cy="90" r="80"/>
                <circle class="gauge-fill" cx="90" cy="90" r="80"
                    stroke="${color}"
                    stroke-dasharray="${circumference}"
                    stroke-dashoffset="${offset}"/>
            </svg>
            <div class="gauge-center">
                <div class="gauge-percentage" style="color: ${color}">${pct}%</div>
                <div class="gauge-label">Flood Risk</div>
            </div>
        </div>
        
        <div class="result-risk-level risk-${result.risk_level}" 
             style="background: ${color}22; color: ${color}; border: 1px solid ${color}33">
            ${result.risk_level} RISK
        </div>
        
        <div class="result-details">
            <div class="result-detail-row">
                <span class="result-detail-label">City</span>
                <span class="result-detail-value">${result.city}</span>
            </div>
            <div class="result-detail-row">
                <span class="result-detail-label">Flood Predicted</span>
                <span class="result-detail-value">${result.flood ? '⚠️ YES' : '✅ NO'}</span>
            </div>
            <div class="result-detail-row">
                <span class="result-detail-label">Probability</span>
                <span class="result-detail-value">${pct}%</span>
            </div>
            <div class="result-detail-row">
                <span class="result-detail-label">Rainfall</span>
                <span class="result-detail-value">${result.features_used.Rainfall} mm</span>
            </div>
            <div class="result-detail-row">
                <span class="result-detail-label">Humidity</span>
                <span class="result-detail-value">${result.features_used.Relative_Humidity}%</span>
            </div>
            <div class="result-detail-row">
                <span class="result-detail-label">Time</span>
                <span class="result-detail-value">${new Date(result.timestamp).toLocaleTimeString()}</span>
            </div>
        </div>
    `;
}

// ─── Alert Modal ────────────────────────────────────────────
function showAlert(result) {
    document.getElementById('alertTitle').textContent = 
        result.risk_level === 'CRITICAL' ? '🚨 CRITICAL Flood Warning!' : '⚠️ High Flood Risk!';
    document.getElementById('alertText').textContent = 
        `${result.city} has a ${(result.probability * 100).toFixed(0)}% flood probability. ` +
        `Rainfall: ${result.features_used.Rainfall}mm, Humidity: ${result.features_used.Relative_Humidity}%. ` +
        `Take necessary precautions immediately.`;
    document.getElementById('alertModal').classList.add('show');
}

function closeAlert() {
    document.getElementById('alertModal').classList.remove('show');
}

// ─── Map ────────────────────────────────────────────────────
async function initMap() {
    if (floodMap) return;
    
    floodMap = L.map('floodMap').setView([22, 79], 5);
    
    L.tileLayer('https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png', {
        attribution: '© CartoDB',
        maxZoom: 18
    }).addTo(floodMap);
    
    await loadMapMarkers();
}

async function loadMapMarkers() {
    const cities = await apiCall('/api/cities');
    if (!cities || !cities.cities) return;
    
    const riskColors = {
        'LOW': '#10b981',
        'MEDIUM': '#f59e0b',
        'HIGH': '#f97316',
        'CRITICAL': '#ef4444'
    };
    
    for (const city of cities.cities) {
        // Predict risk for each city
        const result = await apiCall('/predict', {
            method: 'POST',
            body: JSON.stringify({
                city: city.name,
                max_temp: 30,
                min_temp: 20,
                rainfall: 100,
                humidity: 70,
                wind_speed: 10,
                cloud_coverage: 4,
                bright_sunshine: 6,
                month: new Date().getMonth() + 1
            })
        });
        
        const risk = result ? result.risk_level : 'LOW';
        const prob = result ? (result.probability * 100).toFixed(0) : '?';
        const color = riskColors[risk] || '#10b981';
        
        const marker = L.circleMarker([city.lat, city.lon], {
            radius: risk === 'CRITICAL' ? 14 : risk === 'HIGH' ? 12 : 10,
            fillColor: color,
            color: color,
            weight: 2,
            opacity: 0.9,
            fillOpacity: 0.6
        }).addTo(floodMap);
        
        marker.bindPopup(`
            <div style="font-family: Inter, sans-serif;">
                <strong style="font-size: 16px;">${city.name}</strong><br/>
                <span style="color: ${color}; font-weight: 700;">● ${risk}</span><br/>
                Probability: <strong>${prob}%</strong><br/>
                Alt: ${city.alt}m
            </div>
        `);
    }
}

async function refreshMap() {
    if (floodMap) {
        floodMap.eachLayer(layer => {
            if (layer instanceof L.CircleMarker) {
                floodMap.removeLayer(layer);
            }
        });
        await loadMapMarkers();
    }
}

// ─── IoT Sensor ─────────────────────────────────────────────
function startSensorPolling() {
    loadSensorData();
    sensorRefreshInterval = setInterval(loadSensorData, 5000);
}

function stopSensorPolling() {
    if (sensorRefreshInterval) {
        clearInterval(sensorRefreshInterval);
        sensorRefreshInterval = null;
    }
}

async function loadSensorData() {
    const data = await apiCall('/api/sensor/latest?limit=20');
    if (!data || !data.readings || data.readings.length === 0) return;
    
    const latest = data.readings[0];
    
    // Update live sensor values
    document.getElementById('iotWaterLevel').textContent = latest.water_level?.toFixed(1) || '—';
    document.getElementById('iotTemperature').textContent = latest.temperature?.toFixed(1) || '—';
    document.getElementById('iotHumidity').textContent = latest.humidity?.toFixed(1) || '—';
    document.getElementById('iotRain').textContent = latest.rain_intensity?.toFixed(1) || '—';
    
    // ─── Render ML Prediction ──────────────────────────────
    const predContainer = document.getElementById('iotPredictionContent');
    const pred = latest.ml_prediction;
    
    if (pred) {
        const pct = (pred.probability * 100).toFixed(1);
        const circumference = 2 * Math.PI * 80;
        const offset = circumference - (pred.probability * circumference);
        
        const riskColors = {
            'LOW': '#10b981',
            'MEDIUM': '#f59e0b',
            'HIGH': '#f97316',
            'CRITICAL': '#ef4444'
        };
        const color = riskColors[pred.risk_level] || '#3b82f6';
        
        const riskEmojis = {
            'LOW': '✅',
            'MEDIUM': '⚠️',
            'HIGH': '🔶',
            'CRITICAL': '🚨'
        };
        const emoji = riskEmojis[pred.risk_level] || '🔮';
        
        predContainer.innerHTML = `
            <div class="iot-prediction-layout">
                <div class="iot-prediction-gauge">
                    <div class="risk-gauge">
                        <svg viewBox="0 0 180 180">
                            <circle class="gauge-bg" cx="90" cy="90" r="80"/>
                            <circle class="gauge-fill" cx="90" cy="90" r="80"
                                stroke="${color}"
                                stroke-dasharray="${circumference}"
                                stroke-dashoffset="${offset}"/>
                        </svg>
                        <div class="gauge-center">
                            <div class="gauge-percentage" style="color: ${color}">${pct}%</div>
                            <div class="gauge-label">Flood Risk</div>
                        </div>
                    </div>
                    <div class="result-risk-level risk-${pred.risk_level}" 
                         style="background: ${color}22; color: ${color}; border: 1px solid ${color}33; margin-top: 12px; text-align: center; padding: 8px 16px; border-radius: 8px; font-weight: 700; font-size: 14px;">
                        ${emoji} ${pred.risk_level} RISK
                    </div>
                </div>
                <div class="iot-prediction-details">
                    <h3 style="color: var(--text-primary); margin-bottom: 16px; font-size: 16px;">
                        🧠 ML Analysis from Sensor Data
                    </h3>
                    <div class="pred-detail-grid">
                        <div class="pred-detail-item">
                            <span class="pred-detail-label">Flood Predicted</span>
                            <span class="pred-detail-value" style="color: ${pred.flood ? '#ef4444' : '#10b981'}">
                                ${pred.flood ? '⚠️ YES' : '✅ NO'}
                            </span>
                        </div>
                        <div class="pred-detail-item">
                            <span class="pred-detail-label">Probability</span>
                            <span class="pred-detail-value">${pct}%</span>
                        </div>
                        <div class="pred-detail-item">
                            <span class="pred-detail-label">Est. Rainfall</span>
                            <span class="pred-detail-value">${pred.features_used?.Rainfall?.toFixed(0) || '—'} mm</span>
                        </div>
                        <div class="pred-detail-item">
                            <span class="pred-detail-label">Humidity</span>
                            <span class="pred-detail-value">${pred.features_used?.Relative_Humidity?.toFixed(0) || '—'}%</span>
                        </div>
                        <div class="pred-detail-item">
                            <span class="pred-detail-label">Temperature</span>
                            <span class="pred-detail-value">${pred.features_used?.Max_Temp?.toFixed(1) || '—'}°C</span>
                        </div>
                        <div class="pred-detail-item">
                            <span class="pred-detail-label">Wind Speed</span>
                            <span class="pred-detail-value">${pred.features_used?.Wind_Speed?.toFixed(1) || '—'} km/h</span>
                        </div>
                    </div>
                    <div style="margin-top: 16px; padding: 10px 14px; background: rgba(99,102,241,0.08); border-radius: 8px; border: 1px solid rgba(99,102,241,0.15);">
                        <span style="font-size: 12px; color: var(--text-muted);">
                            📡 Source: ESP32 Sensor → ML Model (Random Forest) → Prediction
                        </span>
                    </div>
                </div>
            </div>
        `;
        
        // Show alert for high risk
        if (pred.risk_level === 'CRITICAL' || pred.risk_level === 'HIGH') {
            const predCard = document.getElementById('iotPredictionCard');
            predCard.style.borderColor = color + '66';
            predCard.style.boxShadow = `0 0 20px ${color}22`;
        }
    } else {
        predContainer.innerHTML = `
            <div class="empty-state">
                <div class="empty-icon">⚠️</div>
                <p>ML model not available<br><small>Sensor data received but prediction could not run</small></p>
            </div>
        `;
    }
    
    // Draw sensor chart
    drawSensorChart(data.readings.reverse());
}

function drawSensorChart(readings) {
    const canvas = document.getElementById('sensorChart');
    const ctx = canvas.getContext('2d');
    
    // Set canvas size
    canvas.width = canvas.parentElement.clientWidth - 48;
    canvas.height = 280;
    
    const w = canvas.width;
    const h = canvas.height;
    const padding = { top: 20, right: 20, bottom: 40, left: 50 };
    const chartW = w - padding.left - padding.right;
    const chartH = h - padding.top - padding.bottom;
    
    // Clear
    ctx.clearRect(0, 0, w, h);
    
    // Data series
    const series = [
        { key: 'water_level', label: 'Water Level', color: '#3b82f6' },
        { key: 'temperature', label: 'Temperature', color: '#ef4444' },
        { key: 'humidity', label: 'Humidity', color: '#10b981' },
        { key: 'rain_intensity', label: 'Rain', color: '#f59e0b' }
    ];
    
    // Find max value across all series
    let maxVal = 0;
    series.forEach(s => {
        readings.forEach(r => {
            if (r[s.key] > maxVal) maxVal = r[s.key];
        });
    });
    maxVal = Math.max(maxVal * 1.1, 10);
    
    // Draw grid
    ctx.strokeStyle = 'rgba(255,255,255,0.05)';
    ctx.lineWidth = 1;
    for (let i = 0; i <= 5; i++) {
        const y = padding.top + (chartH / 5) * i;
        ctx.beginPath();
        ctx.moveTo(padding.left, y);
        ctx.lineTo(w - padding.right, y);
        ctx.stroke();
        
        // Y-axis labels
        ctx.fillStyle = '#64748b';
        ctx.font = '11px JetBrains Mono';
        ctx.textAlign = 'right';
        const val = maxVal - (maxVal / 5) * i;
        ctx.fillText(val.toFixed(0), padding.left - 8, y + 4);
    }
    
    // Draw lines
    series.forEach(s => {
        ctx.strokeStyle = s.color;
        ctx.lineWidth = 2;
        ctx.beginPath();
        
        readings.forEach((r, i) => {
            const x = padding.left + (i / (readings.length - 1 || 1)) * chartW;
            const y = padding.top + chartH - (r[s.key] / maxVal) * chartH;
            
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        });
        
        ctx.stroke();
        
        // Area fill
        const lastX = padding.left + chartW;
        const baseY = padding.top + chartH;
        ctx.lineTo(lastX, baseY);
        ctx.lineTo(padding.left, baseY);
        ctx.closePath();
        ctx.fillStyle = s.color.replace(')', ', 0.05)').replace('rgb', 'rgba');
        ctx.fill();
    });
    
    // Legend
    let legendX = padding.left;
    series.forEach(s => {
        ctx.fillStyle = s.color;
        ctx.fillRect(legendX, h - 15, 12, 3);
        ctx.fillStyle = '#94a3b8';
        ctx.font = '11px Inter';
        ctx.textAlign = 'left';
        ctx.fillText(s.label, legendX + 16, h - 10);
        legendX += ctx.measureText(s.label).width + 36;
    });
}

// ─── History ────────────────────────────────────────────────
async function loadHistory() {
    const data = await apiCall('/api/history?limit=100');
    if (!data || !data.predictions) return;
    
    const tbody = document.getElementById('historyBody');
    
    if (data.predictions.length === 0) {
        tbody.innerHTML = '<tr><td colspan="6" class="empty-state">No history available</td></tr>';
        return;
    }
    
    tbody.innerHTML = data.predictions.map(p => {
        const time = new Date(p.timestamp).toLocaleString();
        return `
            <tr>
                <td style="font-family: 'JetBrains Mono', monospace; font-size: 12px; color: var(--text-muted);">${time}</td>
                <td><strong>${p.city}</strong></td>
                <td style="font-family: 'JetBrains Mono', monospace;">${(p.probability * 100).toFixed(1)}%</td>
                <td><span class="risk-badge risk-${p.risk_level}">${p.risk_level}</span></td>
                <td>${p.features_used?.Rainfall?.toFixed(0) || '—'} mm</td>
                <td>${p.features_used?.Relative_Humidity?.toFixed(0) || '—'}%</td>
            </tr>
        `;
    }).join('');
}

// ─── Initialize ─────────────────────────────────────────────
window.addEventListener('load', () => {
    checkConnection();
    setInterval(checkConnection, 30000); // Reconnect check every 30s
    
    // Load history tab data when switching
    document.querySelector('.nav-link[data-section="history"]').addEventListener('click', loadHistory);
});

// Keyboard navigation
document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') closeAlert();
});
