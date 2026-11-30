import { useEffect, useState } from 'react'
import { listarActivos } from '../services/contabilidadService.js'

export default function ActivosFijos() {
  const [activos, setActivos] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [soloEnUso, setSoloEnUso] = useState(true)

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarActivos(soloEnUso)
      setActivos(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar los activos.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    let activo = true
    cargar().then(() => { if (!activo) return })
    return () => { activo = false }
  }, [soloEnUso])

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Activos fijos</h1>
          <p className="module-subtitle">Gestione los activos fijos de la farmacia.</p>
        </div>
        <label style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <input type="checkbox" checked={soloEnUso} onChange={(e) => setSoloEnUso(e.target.checked)} />
          Solo en uso
        </label>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando activos...</div>
      ) : activos.length === 0 ? (
        <div className="empty-state">No hay activos fijos registrados.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  {Object.keys(activos[0]).map((key) => (
                    <th key={key} scope="col">{key}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {activos.map((a, i) => (
                  <tr key={i}>
                    {Object.values(a).map((val, j) => (
                      <td key={j}>{val !== null && val !== undefined ? String(val) : '—'}</td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}