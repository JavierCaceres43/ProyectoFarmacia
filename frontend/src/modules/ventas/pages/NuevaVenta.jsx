import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  cancelarVenta,
  confirmarVenta,
  listarClientes,
  listarProductos,
  obtenerSesionActual,
  registrarVenta,
} from '../services/ventasService.js'

export default function NuevaVenta() {
  const navigate = useNavigate()
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [sesion, setSesion] = useState(null)
  const [productos, setProductos] = useState([])
  const [clientes, setClientes] = useState([])
  const [cargandoDatos, setCargandoDatos] = useState(true)
  const [idCliente, setIdCliente] = useState('')
  const [aCredito, setACredito] = useState(false)
  const [diasCredito, setDiasCredito] = useState('')
  const [items, setItems] = useState([{ id_producto: '', cantidad: 1, descuento_manual: 0 }])
  const [venta, setVenta] = useState(null)

  useEffect(() => {
    let activo = true
    Promise.all([obtenerSesionActual(), listarProductos(), listarClientes()])
      .then(([s, p, c]) => {
        if (!activo) return
        setSesion(s)
        setProductos(Array.isArray(p) ? p : [])
        setClientes(Array.isArray(c) ? c : [])
      })
      .catch((err) => { if (activo) setError(err.message) })
      .finally(() => { if (activo) setCargandoDatos(false) })
    return () => { activo = false }
  }, [])

  const agregarItem = () => {
    setItems((actual) => [...actual, { id_producto: '', cantidad: 1, descuento_manual: 0 }])
  }

  const cambiarItem = (index, campo, valor) => {
    setItems((actual) => actual.map((item, i) => (i === index ? { ...item, [campo]: valor } : item)))
  }

  const eliminarItem = (index) => {
    setItems((actual) => actual.filter((_, i) => i !== index))
  }

  const guardar = async (e) => {
    e.preventDefault()
    setGuardando(true)
    setError('')
    setExito('')
    setVenta(null)
    try {
      const detalle = items.map((item) => ({
        id_producto: Number(item.id_producto),
        cantidad: Number(item.cantidad),
        descuento_manual: Number(item.descuento_manual || 0),
      }))
      const resultado = await registrarVenta({
        id_sesion: sesion?.id_sesion,
        id_cliente: idCliente ? Number(idCliente) : null,
        detalle,
      })
      setVenta(resultado)
      setExito(`Venta ${resultado?.id_venta || ''} registrada en estado Pendiente.`)
    } catch (err) {
      setError(err.message || 'No se pudo registrar la venta.')
    } finally {
      setGuardando(false)
    }
  }

  const confirmar = async () => {
    setGuardando(true)
    setError('')
    setExito('')
    try {
      const resultado = await confirmarVenta(venta.id_venta, {
        a_credito: aCredito,
        dias_credito: aCredito && diasCredito ? Number(diasCredito) : null,
      })
      setVenta((actual) => ({ ...actual, ...resultado, estado: 'Confirmada' }))
      setExito(`Venta ${venta.id_venta} confirmada.`)
    } catch (err) {
      setError(err.message || 'No se pudo confirmar la venta.')
    } finally {
      setGuardando(false)
    }
  }

  const cancelar = async () => {
    setGuardando(true)
    setError('')
    setExito('')
    try {
      await cancelarVenta(venta.id_venta)
      setVenta((actual) => ({ ...actual, estado: 'Anulada' }))
      setExito(`Venta ${venta.id_venta} cancelada; la reserva fue liberada.`)
    } catch (err) {
      setError(err.message || 'No se pudo cancelar la venta.')
    } finally {
      setGuardando(false)
    }
  }

  if (cargandoDatos) return <div className="module-page"><div className="loading-state">Cargando datos...</div></div>

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Nueva venta</h1>
          <p className="module-subtitle">Registre, cobre y confirme una venta en tres pasos.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      {!sesion && (
        <div className="alert alert-warning" role="status">
          No hay una sesión de caja abierta para su usuario. Abra una caja antes de vender.
        </div>
      )}

      <div className="card form-card">
        <form onSubmit={guardar}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="sesion">Caja / sesión</label>
              <input
                id="sesion"
                value={sesion ? `${sesion.caja || 'Caja'} #${sesion.id_sesion}` : 'Sin sesión abierta'}
                disabled
                readOnly
              />
            </div>
            <div className="form-group">
              <label htmlFor="id_cliente">Cliente (opcional)</label>
              <select id="id_cliente" value={idCliente} onChange={(e) => setIdCliente(e.target.value)}>
                <option value="">Sin cliente (contado rápido)</option>
                {clientes.map((cliente) => (
                  <option key={cliente.id_cliente} value={cliente.id_cliente}>
                    {cliente.nombre}{cliente.documento ? ` · ${cliente.documento}` : ''}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <h3 style={{ marginTop: '16px', marginBottom: '8px' }}>Detalle</h3>
          {items.map((item, index) => {
            const producto = productos.find((p) => p.id_producto === Number(item.id_producto))
            return (
              <div key={index} className="form-grid" style={{ marginBottom: '8px' }}>
                <div className="form-group">
                  <label>Producto</label>
                  <select
                    value={item.id_producto}
                    onChange={(e) => cambiarItem(index, 'id_producto', e.target.value)}
                    required
                  >
                    <option value="">Seleccione...</option>
                    {productos.map((p) => (
                      <option key={p.id_producto} value={p.id_producto}>
                        {p.nombre} · Bs {p.precio_venta} · {p.stock_disponible} und.
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label>Cantidad</label>
                  <input
                    type="number"
                    value={item.cantidad}
                    onChange={(e) => cambiarItem(index, 'cantidad', e.target.value)}
                    required
                    min="1"
                    step="1"
                  />
                </div>
                <div className="form-group">
                  <label>Descuento manual (Bs)</label>
                  <input
                    type="number"
                    value={item.descuento_manual}
                    onChange={(e) => cambiarItem(index, 'descuento_manual', e.target.value)}
                    min="0"
                    step="0.01"
                  />
                </div>
                <div className="form-group" style={{ display: 'flex', alignItems: 'flex-end' }}>
                  <button
                    type="button"
                    className="btn btn-small btn-danger"
                    onClick={() => eliminarItem(index)}
                    disabled={items.length === 1}
                  >
                    Eliminar
                  </button>
                </div>
                {producto && (
                  <div className="form-group form-group-full">
                    <span className="module-subtitle">Precio vigente: Bs {producto.precio_venta}</span>
                  </div>
                )}
              </div>
            )
          })}
          <button type="button" className="btn btn-outline" onClick={agregarItem} style={{ marginBottom: '16px' }}>
            Agregar item
          </button>

          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando || !sesion || !productos.length}>
              {guardando ? 'Registrando...' : 'Registrar venta'}
            </button>
          </div>
        </form>
      </div>

      {venta && (
        <div className="card form-card ventas-actions">
          <h3>Venta #{venta.id_venta} · {venta.estado || 'Pendiente'}</h3>
          <p className="module-subtitle">Total Bs {venta.total ?? '—'} · Descuento Bs {venta.descuento_total ?? '—'}</p>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="a_credito">Dejar saldo a crédito</label>
              <input
                id="a_credito"
                type="checkbox"
                checked={aCredito}
                onChange={(e) => setACredito(e.target.checked)}
                disabled={venta.estado === 'Confirmada' || venta.estado === 'Anulada'}
              />
            </div>
            {aCredito && (
              <div className="form-group">
                <label htmlFor="dias_credito">Días de crédito (opcional)</label>
                <input
                  id="dias_credito"
                  type="number"
                  min="1"
                  value={diasCredito}
                  onChange={(e) => setDiasCredito(e.target.value)}
                />
              </div>
            )}
          </div>
          <div className="modal-actions">
            <button
              type="button"
              className="btn btn-outline"
              disabled={guardando}
              onClick={() => navigate('/dashboard/ventas/cobros', { state: { id_venta: venta.id_venta } })}
            >
              Registrar cobro
            </button>
            <button
              type="button"
              className="btn btn-primary"
              disabled={guardando || venta.estado !== 'Pendiente'}
              onClick={confirmar}
            >
              Confirmar venta
            </button>
            <button
              type="button"
              className="btn btn-danger"
              disabled={guardando || venta.estado !== 'Pendiente'}
              onClick={cancelar}
            >
              Cancelar venta
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
