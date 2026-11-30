import { useEffect, useState } from 'react'
import { libroMayor, listarCuentas } from '../services/contabilidadService.js'

export default function LibroMayor() {
  const [datos, setDatos] = useState([])
  const [cuentas, setCuentas] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState({ id_cuenta: '', desde: '', hasta: '' })

  useEffect(() => {
    listarCuentas().then((d) => setCuentas(Array.isArray(d) ? d : [])).catch(() => {})
  }, [])

  const buscar = async () => {
    if (!filtros.id_cuenta || !filtros.desde || !filtros.hasta) {
      setError('La cuenta y las fechas son obligatorias.')
      return
    }
    setCargando(true)
    setError('')
    try {
      const res = await libroMayor(filtros)
      setDatos(Array.isArray(res) ? res : [])
    } catch (err) {
      setError(err.message || 'No se pudo generar el libro mayor.')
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
          <p className="module-kicker">Contabilidad</p>
          <h1>Libro mayor</h1>
          <p className="module-subtitle">Consulte el libro mayor contable.</p>
        </div>
      </div>

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="id_cuenta">Cuenta</label>
            <select id="id_cuenta" name="id_cuenta" value={filtros.id_cuenta} onChange={cambiarFiltro}>
              <option value="">Seleccione...</option>
              {cuentas.map((c, i) => (
                <option key={i} value={c.id_cuenta}>{c.codigo} - {c.nombre}</option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="desde">Desde</label>
            <input id="desde" name="desde" type="date" value={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="hasta">Hasta</label>
            <input id="hasta" name="hasta" type="date" value={filtros.hasta} onChange={cambiarFiltro} />
          </div>
          <button type="button" className="btn btn-primary" onClick={buscar} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando libro mayor...</div>
      ) : datos.length === 0 ? (
        <div className="empty-state">No hay datos para el libro mayor.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  {Object.keys(datos[0]).map((key) => (
                    <th key={key} scope="col">{key}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {datos.map((fila, i) => (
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