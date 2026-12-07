import { useEffect, useState } from 'react'
import { reporteInventario } from '../services/reportesService.js'
import { formatearCelda } from '../formato.js'

export default function ReporteInventario() {
  const [reporte, setReporte] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [diasVencimiento, setDiasVencimiento] = useState('60')

  const buscar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await reporteInventario({ dias_vencimiento: diasVencimiento })
      setReporte(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudo generar el reporte.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    let activo = true
    buscar().then(() => { if (!activo) return })
    return () => { activo = false }
  }, [])

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Inventario valorizado</h1>
          <p className="module-subtitle">Consulte el reporte de inventario valorizado.</p>
        </div>
      </div>

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="dias_vencimiento">Días de vencimiento</label>
            <input id="dias_vencimiento" type="number" value={diasVencimiento} onChange={(e) => setDiasVencimiento(e.target.value)} />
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
                      <td key={j}>{formatearCelda(val)}</td>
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