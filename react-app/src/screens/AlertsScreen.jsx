import { useState, useEffect } from 'react'

export default function AlertsScreen() {
  const [alerts, setAlerts] = useState([])

  useEffect(() => {
    fetch('/api/history?limit=50')
      .then(r => r.json())
      .then(d => {
        const preds = d.predictions || []
        setAlerts(preds.filter(p => p.risk_level === 'HIGH' || p.risk_level === 'CRITICAL'))
      })
      .catch(() => {})
  }, [])

  return (
    <div className="screen-scroll">
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <h3 className="sec-title">Alerts</h3>
        <span className="muted">{alerts.length} warnings</span>
      </div>

      {alerts.length === 0 ? (
        <div className="empty">
          <div style={{ fontSize: 48, marginBottom: 12 }}>✅</div>
          No alerts. All clear!
        </div>
      ) : (
        <div className="pred-list">
          {alerts.map((a, i) => {
            const prob = Math.round((a.probability || 0) * 100)
            return (
              <div className="alert-item" key={i}>
                <div className="alert-icon">🚨</div>
                <div className="alert-body">
                  <div className="alert-msg">
                    {a.risk_level} flood risk detected in <strong>{a.city || 'Unknown'}</strong> — {prob}% probability
                  </div>
                  <div className="pred-time">{a.timestamp ? new Date(a.timestamp).toLocaleString() : ''}</div>
                </div>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
