import { useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  cancelarVenta,
  confirmarVenta,
  listarClientes,
  listarMediosPago,
  listarPresentaciones,
  listarProductos,
  obtenerSesionActual,
  registrarCobro,
  registrarVenta,
} from '../services/ventasService.js'
import { Money, SeccionVacia, formatoBs } from '../components/VentasUI.jsx'

export default function NuevaVenta() {
  const navigate = useNavigate()
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [sesion, setSesion] = useState(null)
  const [productos, setProductos] = useState([])
  const [clientes, setClientes] = useState([])
  const [medios, setMedios] = useState([])
  const [cargandoDatos, setCargandoDatos] = useState(true)
  const [buscarProducto, setBuscarProducto] = useState('')
  const [idCliente, setIdCliente] = useState('')
  const [aCredito, setACredito] = useState(false)
  const [diasCredito, setDiasCredito] = useState('')
  const [items, setItems] = useState([{ id_producto: '', cantidad: 1, descuento_manual: 0, id_presentacion: '' }])
  const [presentaciones, setPresentaciones] = useState({})
  const [venta, setVenta] = useState(null)

  useEffect(() => {
    let activo = true
    Promise.all([obtenerSesionActual(), listarProductos(), listarClientes(), listarMediosPago()])
      .then(([s, p, c, m]) => {
        if (!activo) return
        setSesion(s)
        setProductos(Array.isArray(p) ? p : [])
        setClientes(Array.isArray(c) ? c : [])
        setMedios(Array.isArray(m) ? m : [])
      })
      .catch((err) => { if (activo) setError(err.message) })
      .finally(() => { if (activo) setCargandoDatos(false) })
    return () => { activo = false }
  }, [])

  const productosFiltrados = useMemo(() => {
    const texto = buscarProducto.trim().toLowerCase()
    if (!texto) return productos
    return productos.filter((p) => (
      p.nombre?.toLowerCase().includes(texto)
      || p.marca?.toLowerCase().includes(texto)
      || String(p.id_producto).includes(texto)
    ))
  }, [productos, buscarProducto])

  const idsProducto = items.map((i) => i.id_producto).filter(Boolean).join(',')

  useEffect(() => {
    let activo = true
    const ids = idsProducto.split(',').filter(Boolean)
    Promise.all(ids.map((id) => listarPresentaciones(id).then((datos) => [id, Array.isArray(datos) ? datos : []])))
      .then((pares) => { if (activo) setPresentaciones(Object.fromEntries(pares)) })
      .catch(() => { if (activo) setPresentaciones({}) })
    return () => { activo = false }
  }, [idsProducto])

  const carrito = useMemo(() => items.map((item) => {
    const producto = productos.find((p) => p.id_producto === Number(item.id_producto))
    const precio = Number(producto?.precio_venta || 0)
    const cantidad = Number(item.cantidad || 0)
    const descuento = Number(item.descuento_manual || 0)
    return { ...item, producto, bruto: precio * cantidad, descuento, subtotal: Math.max(0, precio * cantidad - descuento) }
  }), [items, productos])

  const totales = useMemo(() => ({
    bruto: carrito.reduce((s, i) => s + i.bruto, 0),
    descuento: carrito.reduce((s, i) => s + i.descuento, 0),
    total: carrito.reduce((s, i) => s + i.subtotal, 0),
  }), [carrito])

  const agregarItem = () => {
    setItems((actual) => [...actual, { id_producto: '', cantidad: 1, descuento_manual: 0, id_presentacion: '' }])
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
        ...(item.id_presentacion ? { id_presentacion: Number(item.id_presentacion) } : {}),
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
      if (!aCredito) {
        const medioEfectivo = medios.find((m) => m.tipo === 'Efectivo') || medios[0]
        if (!medioEfectivo?.id_medio) throw new Error('No hay un medio de pago disponible para registrar el cobro en efectivo.')
        const montoCobro = Number(venta?.total || totales.total || 0)
        if (!(montoCobro > 0)) throw new Error('El total de la venta no es válido para registrar el cobro.')
        await registrarCobro({
          id_venta: Number(venta.id_venta),
          id_medio: Number(medioEfectivo.id_medio),
          monto: montoCobro,
          referencia: null,
        })
      }
      const resultado = await confirmarVenta(venta.id_venta, {
        a_credito: aCredito,
        dias_credito: aCredito && diasCredito ? Number(diasCredito) : null,
      })
      setVenta((actual) => ({ ...actual, ...resultado, estado: 'Confirmada' }))
      setExito(aCredito ? `Venta ${venta.id_venta} confirmada a crédito.` : `Venta ${venta.id_venta} cobrada y confirmada.`)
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
          <p className="module-subtitle">Arme el carrito, registre y cierre la venta en tres pasos.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      {!sesion && (
        <div className="alert alert-warning" role="status">
          No hay una sesión de caja abierta para su usuario. Abra una caja antes de vender.
        </div>
      )}

      <div className="ventas-nueva-layout">
        <div className="card form-card">
          <form onSubmit={guardar}>
            <div className="form-grid">
              <div className="form-group">
                <label>Caja / sesión</label>
                <input value={sesion ? `${sesion.caja || 'Caja'} #${sesion.id_sesion}` : 'Sin sesión abierta'} disabled readOnly />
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

            <div className="form-group" style={{ marginTop: '14px' }}>
              <label htmlFor="buscar_producto">Buscar producto</label>
              <input
                id="buscar_producto"
                type="search"
                placeholder="Nombre, marca o código"
                value={buscarProducto}
                onChange={(e) => setBuscarProducto(e.target.value)}
              />
            </div>

            <h3 style={{ marginTop: '16px', marginBottom: '8px' }}>Productos</h3>
            {productosFiltrados.length === 0 ? (
              <SeccionVacia titulo="Sin productos" mensaje="Ajuste la búsqueda o revise el catálogo." />
            ) : (
              <div className="table-card">
                <div className="table-scroll">
                  <table className="data-table">
                    <thead>
                      <tr><th>Producto</th><th>Precio</th><th>Stock</th><th>Agregar</th></tr>
                    </thead>
                    <tbody>
                      {productosFiltrados.slice(0, 12).map((producto) => (
                        <tr key={producto.id_producto}>
                          <td>{producto.nombre}<br /><small>{producto.marca} · {producto.presentacion}</small></td>
                          <td><Money valor={producto.precio_venta} /></td>
                          <td>{producto.stock_disponible}</td>
                          <td>
                            <button
                              type="button"
                              className="btn btn-small"
                              disabled={!sesion || !producto.stock_disponible}
                              onClick={() => {
                                const indice = items.findIndex((i) => Number(i.id_producto) === producto.id_producto)
                                if (indice >= 0) {
                                  cambiarItem(indice, 'cantidad', Number(items[indice].cantidad) + 1)
                                } else {
                                  setItems((actual) => [
                                    ...actual.filter((i) => i.id_producto !== ''),
                                    { id_producto: producto.id_producto, cantidad: 1, descuento_manual: 0, id_presentacion: '' },
                                  ])
                                }
                              }}
                            >
                              Agregar
                            </button>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            )}

            <h3 style={{ marginTop: '16px', marginBottom: '8px' }}>Líneas de la venta</h3>
            {items.map((item, index) => {
              const producto = carrito[index]?.producto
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
                        <option key={p.id_producto} value={p.id_producto}>{p.nombre}</option>
                      ))}
                    </select>
                  </div>
                  <div className="form-group">
                    <label>Presentación</label>
                    <select
                      value={item.id_presentacion}
                      onChange={(e) => cambiarItem(index, 'id_presentacion', e.target.value)}
                      disabled={!item.id_producto}
                    >
                      <option value="">Unidad base (automática)</option>
                      {(presentaciones[item.id_producto] || []).map((p) => (
                        <option key={p.id_presentacion} value={p.id_presentacion}>
                          {p.nombre} · ×{p.factor} · Bs {p.precio_venta}
                        </option>
                      ))}
                    </select>
                  </div>
                  <div className="form-group">
                    <label>Cantidad</label>
                    <div className="ventas-stepper">
                      <button type="button" onClick={() => cambiarItem(index, 'cantidad', Math.max(1, Number(item.cantidad) - 1))}>−</button>
                      <input
                        type="number"
                        value={item.cantidad}
                        min="1"
                        step="1"
                        onChange={(e) => cambiarItem(index, 'cantidad', e.target.value)}
                      />
                      <button type="button" onClick={() => cambiarItem(index, 'cantidad', Number(item.cantidad) + 1)}>+</button>
                    </div>
                  </div>
                  <div className="form-group">
                    <label>Descuento (Bs)</label>
                    <input
                      type="number"
                      value={item.descuento_manual}
                      min="0"
                      step="0.01"
                      onChange={(e) => cambiarItem(index, 'descuento_manual', e.target.value)}
                    />
                  </div>
                  <div className="form-group" style={{ display: 'flex', alignItems: 'flex-end' }}>
                    <button type="button" className="btn btn-small btn-danger" onClick={() => eliminarItem(index)} disabled={items.length === 1}>
                      Quitar
                    </button>
                  </div>
                  {producto && (
                    <div className="form-group form-group-full">
                      <small>{producto.presentacion} · {formatoBs(producto.precio_venta)} c/u</small>
                    </div>
                  )}
                </div>
              )
            })}
            <button type="button" className="btn btn-outline" onClick={agregarItem} style={{ marginBottom: '16px' }}>
              Agregar línea
            </button>

            <div className="modal-actions">
              <button type="submit" className="btn btn-primary" disabled={guardando || !sesion || !carrito.every((i) => i.id_producto)}>
                {guardando ? 'Registrando...' : 'Registrar venta'}
              </button>
            </div>
          </form>
        </div>

        <div className="card ventas-carrito">
          <h2>Resumen de la venta</h2>
          {carrito.every((i) => !i.id_producto) ? (
            <SeccionVacia titulo="Carrito vacío" mensaje="Agregue productos para ver el total." />
          ) : (
            <>
              <div className="ventas-carrito-lista">
                {carrito.filter((i) => i.id_producto).map((linea, index) => (
                  <div key={index} className="ventas-carrito-item">
                    <div>
                      <strong>{linea.producto?.nombre || 'Producto'}</strong>
                      <small>{linea.cantidad} × {formatoBs(linea.producto?.precio_venta)}</small>
                    </div>
                    <Money valor={linea.subtotal} className="numero" />
                  </div>
                ))}
              </div>
              <div className="ventas-totales">
                <div className="ventas-totales-fila"><span>Subtotal</span><Money valor={totales.bruto} /></div>
                <div className="ventas-totales-fila"><span>Descuentos</span><Money valor={totales.descuento} /></div>
                <div className="ventas-totales-fila total"><span>Total</span><Money valor={totales.total} /></div>
              </div>
            </>
          )}

          {venta && (
            <div className="ventas-actions">
              <h3>Venta #{venta.id_venta} · {venta.estado || 'Pendiente'}</h3>
              <p className="module-subtitle">Total <Money valor={venta.total} /> · Descuento <Money valor={venta.descuento_total} /></p>
              <div className="form-group">
                <label htmlFor="a_credito">Dejar saldo a crédito</label>
                <input id="a_credito" type="checkbox" checked={aCredito} onChange={(e) => setACredito(e.target.checked)} disabled={venta.estado !== 'Pendiente'} />
              </div>
              {aCredito && (
                <>
                  <div className="form-group">
                    <label htmlFor="dias_credito">Días de crédito (vacío = plazo del cliente)</label>
                    <input id="dias_credito" type="number" min="1" value={diasCredito} onChange={(e) => setDiasCredito(e.target.value)} />
                  </div>
                  <div className="alert alert-warning" role="status">
                    Si el cliente tiene deuda vencida, la confirmación será bloqueada según `BLOQUEAR_CREDITO_POR_MORA`.
                  </div>
                </>
              )}
              <div className="ventas-row-actions" style={{ marginTop: '12px' }}>
                <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/ventas/cobros', { state: { id_venta: venta.id_venta } })}>
                  Cobrar
                </button>
                <button type="button" className="btn btn-primary" disabled={venta.estado !== 'Pendiente'} onClick={confirmar}>Confirmar</button>
                <button type="button" className="btn btn-danger" disabled={venta.estado !== 'Pendiente'} onClick={cancelar}>Cancelar</button>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}
