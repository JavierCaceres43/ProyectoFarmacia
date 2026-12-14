import { useEffect, useState } from 'react'
import { listarHistorial } from '../services/promocionesService.js'

export default function HistorialCampanas() {
  const [historial, setHistorial] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState({ desde: '', hasta: '' })

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarHistorial(filtros)
      setHistorial(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudo cargar el historial.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    let activo = true
    cargar().then(() => { if (!activo) return })
    return () => { activo = false }
  }, [])

  const cambiarFiltro = (e) => {
    const { name, value } = e.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Promociones y descuentos</p>
          <h1>Historial de campañas</h1>
          <p className="module-subtitle">Consulte el historial de campañas realizadas.</p>
        </div>
      </div>

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="desde">Desde</label>
            <input id="desde" name="desde" type="date" value={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="hasta">Hasta</label>
            <input id="hasta" name="hasta" type="date" value={filtros.hasta} onChange={cambiarFiltro} />
          </div>
          <button type="button" className="btn btn-primary" onClick={cargar}>Buscar</button>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando historial...</div>
      ) : historial.length === 0 ? (
        <div className="empty-state">No hay historial de campañas.</div>
      ) : (
        <div className="card table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Campaña</th>
                  <th scope="col">Promoción</th>
                  <th scope="col">Fecha</th>
                  <th scope="col">Descuento</th>
                  <th scope="col">Estado</th>
                </tr>
              </thead>
              <tbody>
                {historial.map((h, i) => (
                  <tr key={i}>
                    <td>{h.campana || h.nombre_campana || '—'}</td>
                    <td>{h.promocion || h.nombre_promocion || '—'}</td>
                    <td>{h.fecha ? new Date(h.fecha).toLocaleDateString() : '—'}</td>
                    <td>{h.descuento || h.valor_descuento || '—'}</td>
                    <td>{h.estado || '—'}</td>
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