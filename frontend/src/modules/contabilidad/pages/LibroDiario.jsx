import { useEffect, useState } from 'react'
import { libroDiario } from '../services/contabilidadService.js'
import { dinero, fechaCorta, rangoPorDefecto } from '../utils.js'

export default function LibroDiario() {
  const [filtros, setFiltros] = useState(rangoPorDefecto)
  const [filas, setFilas] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    libroDiario(filtros)
      .then((datos) => { if (activo) setFilas(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message || 'No se pudo consultar el libro diario.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [filtros.desde, filtros.hasta])

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Libro diario</h1>
          <p className="module-subtitle">Detalle de los asientos por cuenta en el periodo.</p>
        </div>
      </div>

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="ld-desde">Desde</label>
          <input id="ld-desde" type="date" value={filtros.desde} onChange={(e) => setFiltros({ ...filtros, desde: e.target.value })} />
        </div>
        <div className="form-group">
          <label htmlFor="ld-hasta">Hasta</label>
          <input id="ld-hasta" type="date" value={filtros.hasta} onChange={(e) => setFiltros({ ...filtros, hasta: e.target.value })} />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {cargando ? (
        <div className="loading-state" role="status">Consultando...</div>
      ) : filas.length === 0 ? (
        <div className="empty-state">No hay asientos en el periodo seleccionado.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Fecha</th>
                  <th scope="col">Asiento</th>
                  <th scope="col">Glosa</th>
                  <th scope="col">Cuenta</th>
                  <th scope="col">Debe</th>
                  <th scope="col">Haber</th>
                </tr>
              </thead>
              <tbody>
                {filas.map((fila, indice) => (
                  <tr key={`${fila.id_asiento}-${indice}`}>
                    <td>{fechaCorta(fila.fecha)}</td>
                    <td>{fila.id_asiento}</td>
                    <td>{fila.glosa}</td>
                    <td>{fila.codigo} · {fila.nombre}</td>
                    <td>{dinero(fila.debe)}</td>
                    <td>{dinero(fila.haber)}</td>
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
