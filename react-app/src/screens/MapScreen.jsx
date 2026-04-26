import { useState, useEffect, useRef } from 'react'

export default function MapScreen() {
  const mapRef = useRef(null)
  const mapInstance = useRef(null)
  const [cities, setCities] = useState([])

  useEffect(() => {
    fetch('/api/cities').then(r => r.json()).then(d => setCities(d.cities || [])).catch(() => {})
  }, [])

  useEffect(() => {
    if (!mapRef.current || mapInstance.current || !window.L) return
    const L = window.L

    mapInstance.current = L.map(mapRef.current, { zoomControl: false }).setView([22.5, 82], 5)
    L.tileLayer('https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png', {
      attribution: '© CartoDB', maxZoom: 18
    }).addTo(mapInstance.current)
    L.control.zoom({ position: 'topright' }).addTo(mapInstance.current)
  }, [])

  useEffect(() => {
    if (!mapInstance.current || !cities.length || !window.L) return
    const L = window.L

    const floodProne = [
      { name: 'Mumbai', lat: 19.08, lon: 72.88, risk: 'High', info: 'Coastal monsoon floods' },
      { name: 'Dhaka', lat: 23.81, lon: 90.41, risk: 'High', info: 'River delta flooding' },
      { name: 'Chennai', lat: 13.08, lon: 80.27, risk: 'High', info: 'Cyclone & monsoon' },
      { name: 'Kolkata', lat: 22.57, lon: 88.36, risk: 'High', info: 'Ganges delta' },
      { name: 'Patna', lat: 25.61, lon: 85.14, risk: 'High', info: 'Ganges floodplain' },
      { name: 'Guwahati', lat: 26.14, lon: 91.74, risk: 'High', info: 'Brahmaputra floods' },
      { name: 'Sylhet', lat: 24.90, lon: 91.87, risk: 'High', info: 'Flash floods' },
      { name: 'Kerala', lat: 10.85, lon: 76.27, risk: 'High', info: '2018/2019 floods' },
      { name: 'Delhi', lat: 28.61, lon: 77.21, risk: 'Medium', info: 'Yamuna flooding' },
      { name: 'Hyderabad', lat: 17.39, lon: 78.49, risk: 'Medium', info: 'Urban flooding' },
      { name: 'Bengaluru', lat: 12.97, lon: 77.59, risk: 'Medium', info: 'Urban waterlogging' },
      { name: 'Pune', lat: 18.52, lon: 73.86, risk: 'Medium', info: 'Dam overflow risk' },
    ]

    floodProne.forEach(z => {
      const color = z.risk === 'High' ? '#ef4444' : '#f59e0b'
      L.circleMarker([z.lat, z.lon], {
        radius: z.risk === 'High' ? 12 : 9,
        color, fillColor: color, fillOpacity: 0.3, weight: 2
      }).bindPopup(`<strong>${z.name}</strong><br>${z.info}<br><span style="color:${color}">${z.risk} Risk</span>`)
        .addTo(mapInstance.current)
    })

    cities.forEach(c => {
      L.circleMarker([c.lat, c.lon], {
        radius: 5, color: '#00d4ff', fillColor: '#00d4ff', fillOpacity: 0.4, weight: 1
      }).bindPopup(`<strong>${c.name}</strong><br>Monitored Station`)
        .addTo(mapInstance.current)
    })
  }, [cities])

  return (
    <div className="screen-scroll">
      <h3 className="sec-title">Flood Risk Map</h3>
      <div className="card" style={{ padding: 0, overflow: 'hidden' }}>
        <div ref={mapRef} style={{ height: 380, borderRadius: '16px 16px 0 0' }} />
        <div className="map-legend">
          <span><span className="ldot" style={{ background: '#ef4444' }} /> High Risk</span>
          <span><span className="ldot" style={{ background: '#f59e0b' }} /> Medium Risk</span>
          <span><span className="ldot" style={{ background: '#00d4ff' }} /> Stations</span>
        </div>
      </div>

      <h3 className="sec-title">Flood-Prone Areas</h3>
      <div className="pred-list">
        {[
          { n: 'Mumbai', i: 'Coastal monsoon floods', r: 'High' },
          { n: 'Dhaka', i: 'River delta flooding', r: 'High' },
          { n: 'Chennai', i: 'Cyclone & monsoon', r: 'High' },
          { n: 'Kolkata', i: 'Ganges delta tidal', r: 'High' },
          { n: 'Patna', i: 'Ganges floodplain', r: 'High' },
          { n: 'Guwahati', i: 'Brahmaputra floods', r: 'High' },
          { n: 'Kerala', i: '2018/2019 floods', r: 'High' },
          { n: 'Delhi', i: 'Yamuna river flooding', r: 'Medium' },
          { n: 'Hyderabad', i: 'Urban monsoon flooding', r: 'Medium' },
          { n: 'Bengaluru', i: 'Urban waterlogging', r: 'Medium' },
        ].map((s, i) => (
          <div className="pred-item" key={i}>
            <div className={`pred-badge ${s.r === 'High' ? 'high' : 'med'}`}>{s.r === 'High' ? '🔴' : '🟡'}</div>
            <div className="pred-info">
              <div className="pred-city">{s.n}</div>
              <div className="pred-time">{s.i}</div>
            </div>
            <div className={`pred-level ${s.r === 'High' ? 'high' : 'med'}`}>{s.r}</div>
          </div>
        ))}
      </div>
    </div>
  )
}
