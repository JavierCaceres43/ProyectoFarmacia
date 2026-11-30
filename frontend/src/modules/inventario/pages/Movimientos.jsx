import { useEffect, useState } from 'react'
import { listarMovimientos, listarProductos } from '../services/inventarioService.js'
import { formatearFecha, numero } from '../utils.js'
import '../inventario.css'

export default function Movimientos() {
  const [productos, setProductos] = useState([])
  const [filtros, setFiltros] = useState({
    idProducto: '',
    idLote: '',
    desde: '',
    hasta: '',
  })
  const [aplicados, setAplicados] = useState({
    id_producto: '',
    id_lote: '',
    desde: '',
    hasta: '',
  })
  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    listarProductos()
      .then((data) => {
        if (activo) setProductos(Array.isArray(data) ? data : [])
      })
      .catch(() => {
        if (activo) setProductos([])
      })
    return () => {
      activo = false
    }
  }, [])

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    listarMovimientos(aplicados)
      .then((data) => {
        if (activo) setItems(Array.isArray(data) ? data : [])
      })
      .catch((err) => {
        if (activo) {
          setItems([])
          setError(err?.message || 'No se pudieron cargar los movimientos.')
        }
      })
      .finally(() => {
        if (activo) setCargando(false)
      })
    return () => {
      activo = false
    }
  }, [aplicados])

  function buscar(event) {
    if (event) event.preventDefault()
    setAplicados({
      id_producto: filtros.idProducto,
      id_lote: filtros.idLote,
      desde: filtros.desde,
      hasta: filtros.hasta,
    })
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Inventario</p>
          <h1>Movimientos (kardex)</h1>
          <p className="module-subtitle">Historial de entradas, salidas y ajustes por lote.</p>
        </div>
      </div>

      {error && <p className="inventario-nota inventario-nota-error">Error: {error}</p>}

      <form className="toolbar" onSubmit={buscar}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="inv-mov-producto">Producto</label>
            <select
              id="inv-mov-producto"
              value={filtros.idProducto}
              onChange={(e) => setFiltros({ ...filtros, idProducto: e.target.value })}
            >
              <option value="">Todos</option>
              {productos.map((producto) => (
                <option key={producto.id_producto} value={producto.id_producto}>
                  {producto.nombre}
                </option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="inv-mov-lote">ID lote</label>
            <input
              id="inv-mov-lote"
              type="number"
              min="1"
              value={filtros.idLote}
              onChange={(e) => setFiltros({ ...filtros, idLote: e.target.value })}
              placeholder="Opcional"
            />
          </div>
          <div className="form-group">
            <label htmlFor="inv-mov-desde">Desde</label>
            <input
              id="inv-mov-desde"
              type="date"
              value={filtros.desde}
              onChange={(e) => setFiltros({ ...filtros, desde: e.target.value })}
            />
          </div>
          <div className="form-group">
            <label htmlFor="inv-mov-hasta">Hasta</label>
            <input
              id="inv-mov-hasta"
              type="date"
              value={filtros.hasta}
              onChange={(e) => setFiltros({ ...filtros, hasta: e.target.value })}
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
                <th>Fecha</th>
                <th>Producto</th>
                <th>Lote</th>
                <th>Tipo</th>
                <th className="inventario-num">Cantidad</th>
                <th>Motivo</th>
                <th>Origen</th>
                <th>Usuario</th>
              </tr>
            </thead>
            <tbody>
              {!cargando && items.length === 0 && (
                <tr>
                  <td colSpan={8}>No hay movimientos para los filtros seleccionados.</td>
                </tr>
              )}
              {items.map((fila) => (
                <tr key={fila.id_movimiento}>
                  <td>{formatearFecha(fila.fecha)}</td>
                  <td>{fila.producto}</td>
                  <td>{fila.numero_lote}</td>
                  <td>{fila.tipo}</td>
                  <td className="inventario-num">{numero(fila.cantidad)}</td>
                  <td>{fila.motivo}</td>
                  <td>{fila.tipo_origen || '—'}</td>
                  <td>{fila.usuario}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}
