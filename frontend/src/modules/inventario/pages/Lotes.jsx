import { useEffect, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  bloquearLote,
  corregirVencimiento,
  desbloquearLote,
  listarLotes,
  listarProductos,
} from '../services/inventarioService.js'
import { claseEstado, formatearFecha, hoyISO, numero } from '../utils.js'
import '../inventario.css'

const idInicial = () => new URLSearchParams(window.location.search).get('id_producto') || ''

export default function Lotes() {
  const { tienePermiso } = useAuth()
  const puedeAjustar = tienePermiso('INVENTARIO_AJUSTAR')
  const puedeAprobar = tienePermiso('INVENTARIO_AJUSTE_APROBAR')

  const [productos, setProductos] = useState([])
  const [idProducto, setIdProducto] = useState(idInicial)
  const [incluirAgotados, setIncluirAgotados] = useState(false)
  const [aplicados, setAplicados] = useState({
    idProducto: idInicial(),
    incluirAgotados: false,
  })
  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [mensaje, setMensaje] = useState('')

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

  async function cargar(filtros = aplicados) {
    if (!filtros.idProducto) {
      setItems([])
      return
    }
    setCargando(true)
    setError('')
    try {
      const data = await listarLotes(filtros.idProducto, filtros.incluirAgotados)
      setItems(Array.isArray(data) ? data : [])
    } catch (err) {
      setItems([])
      setError(err?.message || 'No se pudieron cargar los lotes.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    if (aplicados.idProducto) cargar(aplicados)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [aplicados])

  function buscar(event) {
    if (event) event.preventDefault()
    setAplicados({ idProducto, incluirAgotados })
  }

  async function ejecutar(accion, fila, texto) {
    setMensaje('')
    try {
      await accion()
      setMensaje(texto)
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo completar la acción.')
    }
  }

  function onBloquear(fila) {
    const motivo = window.prompt(`Motivo para bloquear el lote ${fila.numero_lote}:`, '')
    if (motivo === null) return
    ejecutar(() => bloquearLote(fila.id_lote, { motivo }), fila, 'Lote bloqueado.')
  }

  function onDesbloquear(fila) {
    const motivo = window.prompt(`Motivo para desbloquear el lote ${fila.numero_lote}:`, '')
    if (motivo === null) return
    ejecutar(() => desbloquearLote(fila.id_lote, { motivo }), fila, 'Lote desbloqueado.')
  }

  function onCorregir(fila) {
    const nuevaFecha = window.prompt(
      `Nueva fecha de vencimiento del lote ${fila.numero_lote} (AAAA-MM-DD):`,
      fila.fecha_vencimiento ? String(fila.fecha_vencimiento).slice(0, 10) : hoyISO(),
    )
    if (nuevaFecha === null) return
    const motivo = window.prompt('Motivo de la corrección:', '')
    if (motivo === null) return
    ejecutar(
      () => corregirVencimiento(fila.id_lote, { nueva_fecha: nuevaFecha, motivo }),
      fila,
      'Vencimiento corregido.',
    )
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Inventario</p>
          <h1>Lotes</h1>
          <p className="module-subtitle">Existencias por lote, vencimientos y acciones autorizadas.</p>
        </div>
      </div>

      {error && <p className="inventario-nota inventario-nota-error">Error: {error}</p>}
      {mensaje && <p className="inventario-msg inventario-msg-ok">{mensaje}</p>}

      <form className="toolbar" onSubmit={buscar}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="inv-lote-producto">Producto</label>
            <select
              id="inv-lote-producto"
              value={idProducto}
              onChange={(e) => setIdProducto(e.target.value)}
            >
              <option value="">Seleccionar...</option>
              {productos.map((producto) => (
                <option key={producto.id_producto} value={producto.id_producto}>
                  {producto.nombre}
                </option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={incluirAgotados}
                onChange={(e) => setIncluirAgotados(e.target.checked)}
              />{' '}
              Incluir agotados
            </label>
          </div>
          <button type="submit" className="btn btn-outline">Buscar</button>
        </div>
      </form>

      <div className="card table-card" style={{ opacity: cargando ? 0.6 : 1 }}>
        <div className="table-scroll">
          <table className="data-table">
            <thead>
              <tr>
                <th>Nº lote</th>
                <th>Vencimiento</th>
                <th className="inventario-num">Días</th>
                <th className="inventario-num">Cantidad</th>
                <th className="inventario-num">Reservada</th>
                <th className="inventario-num">Disponible</th>
                <th className="inventario-num">No vendible</th>
                <th>Estado</th>
                <th>Acciones</th>
              </tr>
            </thead>
            <tbody>
              {!cargando && aplicados.idProducto && items.length === 0 && (
                <tr>
                  <td colSpan={9}>Este producto no tiene lotes con los filtros seleccionados.</td>
                </tr>
              )}
              {!aplicados.idProducto && (
                <tr>
                  <td colSpan={9}>Seleccione un producto para ver sus lotes.</td>
                </tr>
              )}
              {items.map((fila) => (
                <tr key={fila.id_lote}>
                  <td>{fila.numero_lote}</td>
                  <td>{formatearFecha(fila.fecha_vencimiento)}</td>
                  <td className="inventario-num">{fila.dias_para_vencer ?? '—'}</td>
                  <td className="inventario-num">{fila.cantidad}</td>
                  <td className="inventario-num">{fila.cantidad_reservada}</td>
                  <td className="inventario-num">{fila.disponible}</td>
                  <td className="inventario-num">{numero(fila.stock_no_vendible)}</td>
                  <td><span className={claseEstado(fila.estado)}>{fila.estado}</span></td>
                  <td className="cell-actions">
                    {fila.estado === 'Bloqueado' && puedeAprobar && (
                      <button type="button" className="btn btn-outline" onClick={() => onDesbloquear(fila)}>
                        Desbloquear
                      </button>
                    )}
                    {fila.estado !== 'Bloqueado' && puedeAjustar && (
                      <button type="button" className="btn btn-outline" onClick={() => onBloquear(fila)}>
                        Bloquear
                      </button>
                    )}
                    {puedeAprobar && (
                      <button type="button" className="btn btn-outline" onClick={() => onCorregir(fila)}>
                        Corregir vencimiento
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
      <p className="inventario-nota">
        «Disponible» descuenta reservas y excluye lotes bloqueados o vencidos. Desbloquear y
        corregir vencimientos requieren permiso de aprobación de ajustes.
      </p>
    </div>
  )
}
