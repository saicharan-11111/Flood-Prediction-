import { useState, useEffect } from 'react'

export default function HistoryScreen() {
  const [items, setItems] = useState([])

  useEffect(() => {
    fetch('/api/history?limit=50')
      .then(r => r.json())
      .then(d => setItems(d.predictions || []))
      .catch(() => {})
  }, [])

  return (
    <div className="screen-scroll">
      <h3 className="sec-title">Prediction History</h3>

      {items.length === 0 ? (
        <div className="empty">No predictions yet. Make your first prediction!</div>
      ) : (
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
      )}

      <h3 className="sec-title" style={{ marginTop: 24 }}>Statistics</h3>
      <div className="card">
        <div className="metrics-grid">
          <div className="metric">
            <span className="metric-lbl">Total</span>
            <span className="metric-val">{items.length}</span>
          </div>
          <div className="metric">
            <span className="metric-lbl">High Risk</span>
            <span className="metric-val" style={{ color: '#ef4444' }}>
              {items.filter(p => p.risk_level === 'HIGH' || p.risk_level === 'CRITICAL').length}
            </span>
          </div>
          <div className="metric">
            <span className="metric-lbl">Medium</span>
            <span className="metric-val" style={{ color: '#f59e0b' }}>
              {items.filter(p => p.risk_level === 'MEDIUM').length}
            </span>
          </div>
          <div className="metric">
            <span className="metric-lbl">Low</span>
            <span className="metric-val" style={{ color: '#10b981' }}>
              {items.filter(p => p.risk_level === 'LOW').length}
            </span>
          </div>
        </div>
      </div>
    </div>
  )
}
