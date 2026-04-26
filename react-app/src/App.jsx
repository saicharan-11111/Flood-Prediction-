import { useState, useEffect, useCallback } from 'react'
import HomeScreen from './screens/HomeScreen'
import PredictScreen from './screens/PredictScreen'
import MapScreen from './screens/MapScreen'
import IoTScreen from './screens/IoTScreen'
import HistoryScreen from './screens/HistoryScreen'
import AlertsScreen from './screens/AlertsScreen'

const TABS = [
  { id: 'home', label: 'Home', icon: '⌂' },
  { id: 'predict', label: 'Predict', icon: '⚡' },
  { id: 'map', label: 'Map', icon: '🗺' },
  { id: 'iot', label: 'IoT', icon: '📡' },
  { id: 'history', label: 'History', icon: '🕐' },
]

export default function App() {
  const [tab, setTab] = useState('home')
  const [splash, setSplash] = useState(true)
  const [unread, setUnread] = useState(0)
  const [alertModal, setAlertModal] = useState(null)

  useEffect(() => {
    setTimeout(() => setSplash(false), 2200)
    fetchUnread()
    const iv = setInterval(fetchUnread, 20000)
    return () => clearInterval(iv)
  }, [])

  const fetchUnread = async () => {
    try {
      const r = await fetch('/api/sensor/latest')
      // just check connectivity
    } catch {}
  }

  const showAlert = useCallback((msg) => setAlertModal(msg), [])

  if (splash) {
    return (
      <div className="splash">
        <div className="splash-inner">
          <div className="splash-icon">🌊</div>
          <h1 className="splash-title">FloodSense AI</h1>
          <p className="splash-sub">Intelligent Flood Early Warning</p>
          <div className="splash-bar"><div className="splash-fill" /></div>
        </div>
      </div>
    )
  }

  const renderScreen = () => {
    switch (tab) {
      case 'home': return <HomeScreen onNavigate={setTab} />
      case 'predict': return <PredictScreen onAlert={showAlert} />
      case 'map': return <MapScreen />
      case 'iot': return <IoTScreen />
      case 'history': return <HistoryScreen />
      case 'alerts': return <AlertsScreen />
      default: return <HomeScreen onNavigate={setTab} />
    }
  }

  return (
    <div className="app">
      {alertModal && (
        <div className="modal-overlay" onClick={() => setAlertModal(null)}>
          <div className="modal-box" onClick={e => e.stopPropagation()}>
            <div className="modal-icon">🚨</div>
            <h2>Flood Warning</h2>
            <p>{alertModal}</p>
            <button className="btn btn-danger" onClick={() => setAlertModal(null)}>Acknowledge</button>
          </div>
        </div>
      )}

      <header className="header">
        <div className="header-left">
          <span className="logo">🌊</span>
          <div>
            <h1 className="header-title">FloodSense AI</h1>
            <p className="header-sub">{TABS.find(t => t.id === tab)?.label || 'Dashboard'}</p>
          </div>
        </div>
        <button className="header-btn" onClick={() => setTab('alerts')}>
          🔔
          {unread > 0 && <span className="badge">{unread}</span>}
        </button>
      </header>

      <main className="screen-area">
        {renderScreen()}
      </main>

      <nav className="bottom-nav">
        {TABS.map(t => (
          <button
            key={t.id}
            className={`nav-btn ${tab === t.id ? 'active' : ''}`}
            onClick={() => setTab(t.id)}
          >
            <span className="nav-icon">{t.icon}</span>
            <span className="nav-label">{t.label}</span>
          </button>
        ))}
      </nav>
    </div>
  )
}
