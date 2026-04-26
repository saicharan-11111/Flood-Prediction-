import { useState, useEffect } from 'react'

export default function HomeScreen({ onNavigate }) {
  const [stats, setStats] = useState(null)

  useEffect(() => {
    fetch('/api/stats').then(r => r.json()).then(setStats).catch(() => {})
  }, [])

  return (
    <div className="screen-scroll">
      <div className="hero">
        <div className="hero-glow" />
        <div className="hero-inner">
          <div className="status-pill"><span className="dot green" /> System Active</div>
          <h2 className="hero-title">Flood Risk Monitor</h2>
          <p className="hero-desc">AI-powered prediction using real-time weather data and IoT sensors</p>
          <div className="hero-stats">
            <div className="hero-stat">
              <span className="stat-val">{stats?.total || 0}</span>
              <span className="stat-lbl">Predictions</span>
            </div>
            <div className="hero-stat">
              <span className="stat-val">{stats?.high_risk || 0}</span>
              <span className="stat-lbl">Alerts</span>
            </div>
            <div className="hero-stat">
              <span className="stat-val">{stats?.model_accuracy || '--'}</span>
              <span className="stat-lbl">Accuracy</span>
            </div>
          </div>
        </div>
      </div>

      <h3 className="sec-title">Quick Actions</h3>
      <div className="actions-grid">
        {[
          { id: 'predict', icon: '⚡', label: 'Predict', bg: 'linear-gradient(135deg,#00d4ff,#0099cc)' },
          { id: 'map', icon: '🗺', label: 'Map', bg: 'linear-gradient(135deg,#7c3aed,#5b21b6)' },
          { id: 'iot', icon: '📡', label: 'IoT Live', bg: 'linear-gradient(135deg,#10b981,#059669)' },
          { id: 'history', icon: '🕐', label: 'History', bg: 'linear-gradient(135deg,#f59e0b,#d97706)' },
        ].map(a => (
          <button key={a.id} className="action-card" onClick={() => onNavigate(a.id)}>
            <div className="action-icon" style={{ background: a.bg }}>{a.icon}</div>
            <span>{a.label}</span>
          </button>
        ))}
      </div>

      <h3 className="sec-title">Model Status</h3>
      <div className="card">
        <div className="card-row">
          <span className="card-emoji">🧠</span>
          <div>
            <strong>{stats?.model_name || 'Random Forest'}</strong>
            <p className="muted">{stats?.model_accuracy ? `${stats.model_accuracy} accuracy` : 'Loading...'}</p>
          </div>
        </div>
        {stats?.metrics && (
          <div className="metrics-grid">
            {Object.entries(stats.metrics).map(([k, v]) => (
              <div className="metric" key={k}>
                <span className="metric-lbl">{k}</span>
                <span className="metric-val">{typeof v === 'number' ? (v * 100).toFixed(1) + '%' : v}</span>
              </div>
            ))}
          </div>
        )}
      </div>

      <h3 className="sec-title">Recent Predictions</h3>
      <RecentList />
    </div>
  )
}

function RecentList() {
  const [items, setItems] = useState([])
  useEffect(() => {
    fetch('/api/history?limit=5')
      .then(r => r.json())
      .then(d => setItems(d.predictions || []))
      .catch(() => {})
  }, [])

  if (!items.length) return <div className="empty">No predictions yet</div>

  return (
    <div className="pred-list">
      {items.map((p, i) => {
        const prob = Math.round((p.probability || 0) * 100)
        const cls = p.risk_level === 'CRITICAL' || p.risk_level === 'HIGH' ? 'high' : p.risk_level === 'MEDIUM' ? 'med' : 'low'
        return (
          <div className="pred-item" key={i}>
            <div className={`pred-badge ${cls}`}>{prob}%</div>
            <div className="pred-info">
              <div className="pred-city">{p.city || 'Unknown'}</div>
              <div className="pred-time">{p.timestamp ? new Date(p.timestamp).toLocaleString() : ''}</div>
            </div>
            <div className={`pred-level ${cls}`}>{p.risk_level}</div>
          </div>
        )
      })}
    </div>
  )
}
