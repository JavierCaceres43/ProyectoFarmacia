import { useEffect, useState } from 'react'
import { cerrarPeriodo, listarPeriodos, reabrirPeriodo } from '../services/contabilidadService.js'

export default function Periodos() {
  const [periodos, setPeriodos] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [anio, setAnio] = useState(new Date().getFullYear())

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarPeriodos(anio)
      setPeriodos(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar los periodos.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    let activo = true
    cargar().then(() => { if (!activo) return })
    return () => { activo = false }
  }, [anio])

  const cerrar = async (p) => {
    try {
      await cerrarPeriodo(p.anio, p.mes)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo cerrar el periodo.')
    }
  }

  const reabrir = async (p) => {
    const motivo = prompt('Motivo de reapertura:')
    if (motivo === null || !motivo.trim()) return
    try {
      await reabrirPeriodo(p.anio, p.mes, motivo)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo reabrir el periodo.')
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Periodos</h1>
          <p className="module-subtitle">Gestione los periodos contables.</p>
        </div>
        <div className="form-group">
          <label htmlFor="anio">Año</label>
          <input id="anio" type="number" value={anio} onChange={(e) => setAnio(e.target.value)} style={{ width: '100px' }} />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando periodos...</div>
      ) : periodos.length === 0 ? (
        <div className="empty-state">No hay periodos registrados.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  {Object.keys(periodos[0]).map((key) => (
                    <th key={key} scope="col">{key}</th>
                  ))}
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {periodos.map((p, i) => (
                  <tr key={i}>
                    {Object.values(p).map((val, j) => (
                      <td key={j}>{val !== null && val !== undefined ? String(val) : '—'}</td>
                    ))}
                    <td>
                      <div className="cell-actions">
                        <button type="button" className="btn btn-small" onClick={() => cerrar(p)}>Cerrar</button>
                        <button type="button" className="btn btn-small" onClick={() => reabrir(p)}>Reabrir</button>
                      </div>
                    </td>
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