import { useEffect, useState } from 'react'
import { listarCuentas, libroMayor } from '../services/contabilidadService.js'
import { dinero, fechaCorta, rangoPorDefecto } from '../utils.js'

export default function LibroMayor() {
  const [cuentas, setCuentas] = useState([])
  const [filtros, setFiltros] = useState({ ...rangoPorDefecto(), id_cuenta: '' })
  const [filas, setFilas] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    listarCuentas()
      .then((datos) => {
        const lista = Array.isArray(datos) ? datos : []
        setCuentas(lista)
        setFiltros((actual) => ({ ...actual, id_cuenta: actual.id_cuenta || String(lista[0]?.id_cuenta || '') }))
      })
      .catch((err) => setError(err.message || 'No se pudieron cargar las cuentas.'))
  }, [])

  useEffect(() => {
    if (!filtros.id_cuenta) return
    let activo = true
    setCargando(true)
    setError('')
    libroMayor(filtros)
      .then((datos) => { if (activo) setFilas(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message || 'No se pudo consultar el libro mayor.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [filtros.id_cuenta, filtros.desde, filtros.hasta])

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Libro mayor</h1>
          <p className="module-subtitle">Movimientos y saldo acumulado de una cuenta.</p>
        </div>
      </div>

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="lm-cuenta">Cuenta</label>
          <select id="lm-cuenta" value={filtros.id_cuenta} onChange={(e) => setFiltros({ ...filtros, id_cuenta: e.target.value })}>
            <option value="">Seleccione una cuenta</option>
            {cuentas.map((c) => <option key={c.id_cuenta} value={c.id_cuenta}>{c.codigo} · {c.nombre}</option>)}
          </select>
        </div>
        <div className="form-group">
          <label htmlFor="lm-desde">Desde</label>
          <input id="lm-desde" type="date" value={filtros.desde} onChange={(e) => setFiltros({ ...filtros, desde: e.target.value })} />
        </div>
        <div className="form-group">
          <label htmlFor="lm-hasta">Hasta</label>
          <input id="lm-hasta" type="date" value={filtros.hasta} onChange={(e) => setFiltros({ ...filtros, hasta: e.target.value })} />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {!filtros.id_cuenta ? (
        <div className="empty-state">Seleccione una cuenta.</div>
      ) : cargando ? (
        <div className="loading-state" role="status">Consultando...</div>
      ) : filas.length === 0 ? (
        <div className="empty-state">No hay movimientos para esta cuenta en el periodo.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Fecha</th>
                  <th scope="col">Asiento</th>
                  <th scope="col">Glosa</th>
                  <th scope="col">Debe</th>
                  <th scope="col">Haber</th>
                  <th scope="col">Saldo</th>
                </tr>
              </thead>
              <tbody>
                {filas.map((fila, indice) => (
                  <tr key={`${fila.id_asiento}-${indice}`}>
                    <td>{fechaCorta(fila.fecha)}</td>
                    <td>{fila.id_asiento}</td>
                    <td>{fila.glosa}</td>
                    <td>{dinero(fila.debe)}</td>
                    <td>{dinero(fila.haber)}</td>
                    <td>{dinero(fila.saldo)}</td>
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
