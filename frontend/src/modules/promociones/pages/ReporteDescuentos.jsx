import { useEffect, useState } from 'react'
import { reporteDescuentos } from '../services/promocionesService.js'

export default function ReporteDescuentos() {
  const [reporte, setReporte] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState({ desde: '', hasta: '', id_promocion: '' })

  const buscar = async () => {
    if (!filtros.desde || !filtros.hasta) {
      setError('Las fechas de inicio y fin son obligatorias.')
      return
    }
    setCargando(true)
    setError('')
    try {
      const datos = await reporteDescuentos(filtros)
      setReporte(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudo generar el reporte.')
    } finally {
      setCargando(false)
    }
  }

  const cambiarFiltro = (e) => {
    const { name, value } = e.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Promociones y descuentos</p>
          <h1>Reporte de descuentos</h1>
          <p className="module-subtitle">Consulte el reporte de descuentos aplicados.</p>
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
          <div className="form-group">
            <label htmlFor="id_promocion">ID Promoción</label>
            <input id="id_promocion" name="id_promocion" type="number" value={filtros.id_promocion} onChange={cambiarFiltro} />
          </div>
          <button type="button" className="btn btn-primary" onClick={buscar} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando reporte...</div>
      ) : reporte.length === 0 ? (
        <div className="empty-state">No hay datos para el reporte.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  {Object.keys(reporte[0]).map((key) => (
                    <th key={key} scope="col">{key}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {reporte.map((fila, i) => (
                  <tr key={i}>
                    {Object.values(fila).map((val, j) => (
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