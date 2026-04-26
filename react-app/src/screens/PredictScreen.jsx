import { useState } from 'react'

export default function PredictScreen({ onAlert }) {
  const [city, setCity] = useState('Mumbai')
  const [weather, setWeather] = useState(null)
  const [result, setResult] = useState(null)
  const [loading, setLoading] = useState(false)
  const [sliders, setSliders] = useState({
    month: 7, max_temp: 34, min_temp: 25, rainfall: 300,
    humidity: 85, wind_speed: 1.5, cloud_coverage: 5, bright_sunshine: 4
  })

  const fetchWeather = async () => {
    setLoading(true)
    try {
      const r = await fetch(`/api/weather/${encodeURIComponent(city)}`)
      const w = await r.json()
      if (w.error) { alert(w.error); setLoading(false); return }
      setWeather(w)

      const pr = await fetch('/api/predict/weather', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ city })
      })
      const pred = await pr.json()
      setResult(pred)
      if (pred.alert && pred.risk_level) {
        onAlert?.(`${pred.risk_level} flood risk in ${city} (${Math.round(pred.probability * 100)}%)`)
      }
    } catch (e) { alert('Failed to fetch weather') }
    setLoading(false)
  }

  const manualPredict = async () => {
    setLoading(true)
    try {
      const r = await fetch('/predict', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ city, ...sliders })
      })
      const pred = await r.json()
      setResult(pred)
      if (pred.alert) {
        onAlert?.(`${pred.risk_level} flood risk (${Math.round(pred.probability * 100)}%)`)
      }
    } catch { alert('Prediction failed') }
    setLoading(false)
  }

  const updateSlider = (key, val) => setSliders(s => ({ ...s, [key]: parseFloat(val) }))

  const prob = result ? Math.round(result.probability * 100) : 0
  const riskColor = result?.risk_level === 'CRITICAL' ? '#ff1744' : result?.risk_level === 'HIGH' ? '#ff9100' : result?.risk_level === 'MEDIUM' ? '#ffd600' : '#00e676'

  return (
    <div className="screen-scroll">
      <h3 className="sec-title">Weather-Based Prediction</h3>
      <div className="card">
        <label className="input-lbl">City Name</label>
        <div className="input-row">
          <input className="input" value={city} onChange={e => setCity(e.target.value)} placeholder="Enter city..." />
          <button className="btn btn-primary" onClick={fetchWeather} disabled={loading}>
            {loading ? '...' : '🔍 Fetch & Predict'}
          </button>
        </div>

        {weather && (
          <div className="weather-box">
            <div className="weather-head">
              <img src={`https://openweathermap.org/img/wn/${weather.icon || '04d'}@2x.png`} alt="" width="48" />
              <div>
                <strong>{weather.city}</strong>
                <p className="muted">{weather.description}</p>
              </div>
            </div>
            <div className="weather-grid">
              <div className="w-item"><span>🌡️</span><strong>{weather.temp_max}° / {weather.temp_min}°</strong><small>Temperature</small></div>
              <div className="w-item"><span>🌧️</span><strong>{weather.rainfall} mm</strong><small>Rainfall</small></div>
              <div className="w-item"><span>💧</span><strong>{weather.humidity}%</strong><small>Humidity</small></div>
              <div className="w-item"><span>💨</span><strong>{weather.wind_speed} m/s</strong><small>Wind</small></div>
            </div>
          </div>
        )}
      </div>

      <h3 className="sec-title">Manual Prediction</h3>
      <div className="card">
        {[
          { key: 'month', label: 'Month', min: 1, max: 12, step: 1 },
          { key: 'max_temp', label: 'Max Temp (°C)', min: 15, max: 45, step: 0.5 },
          { key: 'min_temp', label: 'Min Temp (°C)', min: 5, max: 30, step: 0.5 },
          { key: 'rainfall', label: 'Rainfall (mm)', min: 0, max: 800, step: 1 },
          { key: 'humidity', label: 'Humidity (%)', min: 20, max: 100, step: 1 },
          { key: 'wind_speed', label: 'Wind Speed (m/s)', min: 0, max: 50, step: 0.5 },
          { key: 'cloud_coverage', label: 'Cloud (oktas)', min: 0, max: 8, step: 0.1 },
          { key: 'bright_sunshine', label: 'Sunshine (hrs)', min: 0, max: 12, step: 0.1 },
        ].map(s => (
          <div className="slider-row" key={s.key}>
            <label>{s.label}</label>
            <input type="range" min={s.min} max={s.max} step={s.step} value={sliders[s.key]}
              onChange={e => updateSlider(s.key, e.target.value)} className="slider" />
            <span className="slider-val">{sliders[s.key]}</span>
          </div>
        ))}
        <button className="btn btn-primary btn-full" onClick={manualPredict} disabled={loading}>
          ⚡ Predict Flood Risk
        </button>
      </div>

      {result && (
        <div className="card result-card" style={{ borderColor: riskColor }}>
          <h3 className="sec-title" style={{ marginTop: 0 }}>Prediction Result</h3>
          <div className="gauge-area">
            <div className="gauge-ring" style={{ '--pct': prob, '--color': riskColor }}>
              <div className="gauge-inner">
                <span className="gauge-val" style={{ color: riskColor }}>{prob}%</span>
                <span className="gauge-lbl" style={{ color: riskColor }}>{result.risk_level}</span>
              </div>
            </div>
          </div>
          <div className="result-grid">
            <div className="result-item"><small>City</small><strong>{result.city}</strong></div>
            <div className="result-item"><small>Probability</small><strong style={{ color: riskColor }}>{prob}%</strong></div>
            <div className="result-item"><small>Risk Level</small><strong style={{ color: riskColor }}>{result.risk_level}</strong></div>
            <div className="result-item"><small>Flood</small><strong>{result.flood ? 'YES' : 'NO'}</strong></div>
          </div>
        </div>
      )}
    </div>
  )
}
