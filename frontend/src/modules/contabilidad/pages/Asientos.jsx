import { useEffect, useState } from 'react'
import { listarAsientos, registrarAjuste, revertirAsiento } from '../services/contabilidadService.js'

export default function Asientos() {
  const [asientos, setAsientos] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState({ desde: '', hasta: '' })

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarAsientos(filtros)
      setAsientos(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar los asientos.')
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

  const revertir = async (a) => {
    const motivo = prompt('Motivo de reversión:')
    if (motivo === null || !motivo.trim()) return
    try {
      await revertirAsiento(a.id_asiento, motivo)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo revertir el asiento.')
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Asientos</h1>
          <p className="module-subtitle">Consulte los asientos contables.</p>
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
        <div className="loading-state" role="status">Cargando asientos...</div>
      ) : asientos.length === 0 ? (
        <div className="empty-state">No hay asientos registrados.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  {Object.keys(asientos[0]).map((key) => (
                    <th key={key} scope="col">{key}</th>
                  ))}
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {asientos.map((a, i) => (
                  <tr key={i}>
                    {Object.values(a).map((val, j) => (
                      <td key={j}>{val !== null && val !== undefined ? String(val) : '—'}</td>
                    ))}
                    <td>
                      <button type="button" className="btn btn-small btn-danger" onClick={() => revertir(a)}>Revertir</button>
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