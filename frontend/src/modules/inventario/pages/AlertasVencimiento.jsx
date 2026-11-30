import { useEffect, useState } from 'react'
import { listarAlertas } from '../services/inventarioService.js'
import { claseSituacion, formatearFecha, numero } from '../utils.js'
import '../inventario.css'

export default function AlertasVencimiento() {
  const [dias, setDias] = useState('60')
  const [consultados, setConsultados] = useState('60')
  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    listarAlertas({ dias: consultados })
      .then((data) => {
        if (activo) setItems(Array.isArray(data) ? data : [])
      })
      .catch((err) => {
        if (activo) {
          setItems([])
          setError(err?.message || 'No se pudieron cargar las alertas.')
        }
      })
      .finally(() => {
        if (activo) setCargando(false)
      })
    return () => {
      activo = false
    }
  }, [consultados])

  function buscar(event) {
    if (event) event.preventDefault()
    setConsultados(dias)
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Inventario</p>
          <h1>Alertas de vencimiento</h1>
          <p className="module-subtitle">Lotes vencidos o próximos a vencer según el plazo indicado.</p>
        </div>
      </div>

      {error && <p className="inventario-nota inventario-nota-error">Error: {error}</p>}

      <form className="toolbar" onSubmit={buscar}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="inv-al-dias">Días de anticipación</label>
            <input
              id="inv-al-dias"
              type="number"
              min="1"
              max="730"
              value={dias}
              onChange={(e) => setDias(e.target.value)}
            />
          </div>
          <button type="submit" className="btn btn-outline">Buscar</button>
        </div>
      </form>

      <div className="card table-card" style={{ opacity: cargando ? 0.6 : 1 }}>
        <div className="table-scroll">
          <table className="data-table">
            <thead>
              <tr>
                <th>Producto</th>
                <th>Presentación</th>
                <th>Lote</th>
                <th>Vencimiento</th>
                <th className="inventario-num">Días restantes</th>
                <th className="inventario-num">Cantidad</th>
                <th>Situación</th>
                <th>Acciones</th>
              </tr>
            </thead>
            <tbody>
              {!cargando && items.length === 0 && (
                <tr>
                  <td colSpan={8}>No hay lotes en el plazo seleccionado.</td>
                </tr>
              )}
              {items.map((fila) => (
                <tr key={fila.id_lote}>
                  <td>{fila.nombre}</td>
                  <td>{fila.presentacion}</td>
                  <td>{fila.numero_lote}</td>
                  <td>{formatearFecha(fila.fecha_vencimiento)}</td>
                  <td className="inventario-num">{numero(fila.dias_restantes)}</td>
                  <td className="inventario-num">{fila.cantidad}</td>
                  <td><span className={claseSituacion(fila.situacion)}>{fila.situacion}</span></td>
                  <td className="cell-actions">
                    <a
                      className="btn btn-outline"
                      href={`/dashboard/inventario/lotes?id_producto=${fila.id_producto}`}
                    >
                      Ver lotes
                    </a>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}
