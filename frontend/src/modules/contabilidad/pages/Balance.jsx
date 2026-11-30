import { useEffect, useState } from 'react'
import { balanceComprobacion } from '../services/contabilidadService.js'
import { dinero, rangoPorDefecto } from '../utils.js'

export default function Balance() {
  const [filtros, setFiltros] = useState(rangoPorDefecto)
  const [filas, setFilas] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    balanceComprobacion(filtros)
      .then((datos) => { if (activo) setFilas(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message || 'No se pudo consultar el balance.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [filtros.desde, filtros.hasta])

  const totales = filas.reduce((acc, fila) => ({
    debe: acc.debe + (Number(fila.total_debe) || 0),
    haber: acc.haber + (Number(fila.total_haber) || 0),
    deudor: acc.deudor + (Number(fila.saldo_deudor) || 0),
    acreedor: acc.acreedor + (Number(fila.saldo_acreedor) || 0),
  }), { debe: 0, haber: 0, deudor: 0, acreedor: 0 })

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Balance de comprobación</h1>
          <p className="module-subtitle">Sumas y saldos de las cuentas en el periodo.</p>
        </div>
      </div>

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="bal-desde">Desde</label>
          <input id="bal-desde" type="date" value={filtros.desde} onChange={(e) => setFiltros({ ...filtros, desde: e.target.value })} />
        </div>
        <div className="form-group">
          <label htmlFor="bal-hasta">Hasta</label>
          <input id="bal-hasta" type="date" value={filtros.hasta} onChange={(e) => setFiltros({ ...filtros, hasta: e.target.value })} />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {cargando ? (
        <div className="loading-state" role="status">Consultando...</div>
      ) : filas.length === 0 ? (
        <div className="empty-state">No hay saldos en el periodo seleccionado.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Código</th>
                  <th scope="col">Cuenta</th>
                  <th scope="col">Tipo</th>
                  <th scope="col">Suma debe</th>
                  <th scope="col">Suma haber</th>
                  <th scope="col">Saldo deudor</th>
                  <th scope="col">Saldo acreedor</th>
                </tr>
              </thead>
              <tbody>
                {filas.map((fila) => (
                  <tr key={fila.codigo}>
                    <td>{fila.codigo}</td>
                    <td>{fila.nombre}</td>
                    <td>{fila.tipo}</td>
                    <td>{dinero(fila.total_debe)}</td>
                    <td>{dinero(fila.total_haber)}</td>
                    <td>{dinero(fila.saldo_deudor)}</td>
                    <td>{dinero(fila.saldo_acreedor)}</td>
                  </tr>
                ))}
                <tr>
                  <th colSpan={3}>Totales</th>
                  <th>{dinero(totales.debe)}</th>
                  <th>{dinero(totales.haber)}</th>
                  <th>{dinero(totales.deudor)}</th>
                  <th>{dinero(totales.acreedor)}</th>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}
