import { useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { productosApi } from '../../../services/api.js'
import { listarProveedores } from '../../proveedores-clientes/services/proveedoresClientesService.js'
import {
  listarMediosPago,
  obtenerCajaAbierta,
  obtenerProducto,
  registrarCompra,
} from '../services/comprasService.js'
import { formatearFecha, formatoMoneda, hoyISO, numero, totalLineas } from '../utils.js'
import '../compras.css'

const DESTINOS = [
  { valor: 'Mercaderia', etiqueta: 'Mercadería' },
  { valor: 'Suministro', etiqueta: 'Suministro' },
  { valor: 'Gasto', etiqueta: 'Gasto' },
  { valor: 'BienDurable', etiqueta: 'Bien durable' },
]

let secuenciaLinea = 0
function lineaVacia() {
  secuenciaLinea += 1
  return { key: secuenciaLinea, idProducto: '', cantidad: '1', costoUnitario: '', destino: 'Mercaderia' }
}

export default function RegistrarCompra() {
  const navigate = useNavigate()
  const { tienePermiso } = useAuth()
  const puedePagar = tienePermiso('COMPRAS_PAGAR')

  const [proveedores, setProveedores] = useState([])
  const [productos, setProductos] = useState([])
  const [medios, setMedios] = useState([])
  const [caja, setCaja] = useState(null)
  const [avisoCatalogos, setAvisoCatalogos] = useState('')

  const [formulario, setFormulario] = useState({
    idProveedor: '',
    fecha: hoyISO(),
    documentoRef: '',
    condicionPago: puedePagar ? 'Credito' : 'Credito',
    idMedioPago: '',
    referenciaPago: '',
  })
  const [lineas, setLineas] = useState([lineaVacia()])
  const [detallesProducto, setDetallesProducto] = useState({})
  const [error, setError] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [cargando, setCargando] = useState(true)

  useEffect(() => {
    let activo = true
    Promise.allSettled([
      listarProveedores({ pagina: 1, tamano: 100 }),
      productosApi.listar({ soloHabilitados: true }),
      listarMediosPago(),
      obtenerCajaAbierta(),
    ]).then(([resProveedores, resProductos, resMedios, resCaja]) => {
      if (!activo) return
      if (resProveedores.status === 'fulfilled') {
        setProveedores(Array.isArray(resProveedores.value?.items) ? resProveedores.value.items : [])
      }
      if (resProductos.status === 'fulfilled') {
        const lista = resProductos.value?.data ?? resProductos.value
        setProductos(Array.isArray(lista) ? lista : [])
      }
      if (resMedios.status === 'fulfilled') {
        setMedios(Array.isArray(resMedios.value) ? resMedios.value : [])
      } else {
        setAvisoCatalogos('No se pudieron cargar los medios de pago. Las compras al contado no estarán disponibles.')
      }
      if (resCaja.status === 'fulfilled') {
        setCaja(resCaja.value || null)
      }
      setCargando(false)
    })
    return () => {
      activo = false
    }
  }, [])

  const medioSeleccionado = useMemo(
    () => medios.find((medio) => String(medio.id_medio) === String(formulario.idMedioPago)) || null,
    [medios, formulario.idMedioPago],
  )

  const requiereCaja = medioSeleccionado?.tipo === 'Efectivo'
  const total = totalLineas(lineas)

  function cambiarCampo(event) {
    const { name, value } = event.target
    setFormulario((actual) => ({ ...actual, [name]: value }))
    setError('')
  }

  function cambiarCondicion(event) {
    const condicion = event.target.value
    setFormulario((actual) => ({
      ...actual,
      condicionPago: condicion,
      idMedioPago: condicion === 'Contado' ? actual.idMedioPago : '',
      referenciaPago: condicion === 'Contado' ? actual.referenciaPago : '',
    }))
    setError('')
  }

  function cambiarLinea(key, campo, valor) {
    setLineas((actual) =>
      actual.map((linea) => (linea.key === key ? { ...linea, [campo]: valor } : linea)),
    )
    setError('')
  }

  async function seleccionarProducto(key, idProducto) {
    cambiarLinea(key, 'idProducto', idProducto)
    if (!idProducto) return
    try {
      const detalle = await obtenerProducto(idProducto)
      if (!detalle) return
      setDetallesProducto((actual) => ({ ...actual, [idProducto]: detalle }))
      if (detalle.precio_costo != null) {
        setLineas((actual) =>
          actual.map((linea) =>
            linea.key === key && !linea.costoUnitario
              ? { ...linea, costoUnitario: String(detalle.precio_costo) }
              : linea,
          ),
        )
      }
    } catch {
      // Si no puede ver el costo, el usuario lo escribe a mano.
    }
  }

  function agregarLinea() {
    setLineas((actual) => [...actual, lineaVacia()])
  }

  function quitarLinea(key) {
    setLineas((actual) => (actual.length === 1 ? actual : actual.filter((linea) => linea.key !== key)))
  }

  function validar() {
    if (!formulario.idProveedor) return 'Seleccione el proveedor.'
    if (!formulario.fecha) return 'Indique la fecha de la compra.'
    if (!formulario.documentoRef.trim()) return 'Escriba el documento de referencia (factura, nota o recibo).'
    if (formulario.documentoRef.trim().length > 50) return 'El documento no puede superar 50 caracteres.'
    if (lineas.length === 0) return 'Agregue al menos un producto.'

    const vistos = new Set()
    for (const linea of lineas) {
      if (!linea.idProducto) return 'Seleccione el producto en todas las líneas.'
      if (vistos.has(linea.idProducto)) return 'Un producto no puede repetirse en la misma compra.'
      vistos.add(linea.idProducto)
      const cantidad = Number(linea.cantidad)
      if (!Number.isInteger(cantidad) || cantidad <= 0) return 'La cantidad debe ser un entero mayor que cero.'
      const costo = Number(linea.costoUnitario)
      if (!Number.isFinite(costo) || costo < 0) return 'El costo unitario debe ser mayor o igual a cero.'
    }

    if (formulario.condicionPago === 'Contado') {
      if (!puedePagar) return 'No tiene permiso para pagar compras al contado.'
      if (!formulario.idMedioPago) return 'Seleccione el medio de pago de la compra al contado.'
      if (medioSeleccionado?.exige_referencia && !formulario.referenciaPago.trim()) {
        return 'El medio de pago elegido exige una referencia.'
      }
      if (requiereCaja && !caja) return 'El pago en efectivo requiere una caja abierta.'
    }
    return ''
  }

  async function guardar(event) {
    event.preventDefault()
    if (guardando) return
    const mensaje = validar()
    if (mensaje) {
      setError(mensaje)
      return
    }
    setError('')
    setGuardando(true)
    try {
      const datos = {
        id_proveedor: Number(formulario.idProveedor),
        fecha: formulario.fecha,
        documento_ref: formulario.documentoRef.trim(),
        condicion_pago: formulario.condicionPago,
        detalle: lineas.map((linea) => ({
          id_producto: Number(linea.idProducto),
          cantidad: Number(linea.cantidad),
          costo_unitario: Number(linea.costoUnitario),
          destino: linea.destino,
        })),
      }
      if (formulario.condicionPago === 'Contado') {
        datos.id_medio_pago = Number(formulario.idMedioPago)
        if (formulario.referenciaPago.trim()) datos.referencia_pago = formulario.referenciaPago.trim()
        if (requiereCaja && caja) datos.id_sesion = caja.id_sesion
      }
      const creada = await registrarCompra(datos)
      navigate(`/dashboard/compras/${creada.id_compra}`, { replace: true })
    } catch (err) {
      setError(err?.message || 'No se pudo registrar la compra.')
    } finally {
      setGuardando(false)
    }
  }

  if (cargando) {
    return (
      <div className="module-page">
        <div className="loading-state" role="status">Cargando catálogos...</div>
      </div>
    )
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Compras y gastos</p>
          <h1>Registrar compra</h1>
          <p className="module-subtitle">
            Registre la compra tal como la entrega el proveedor. La recepción de la mercadería se hace después,
            cuando llegue físicamente.
          </p>
        </div>
        <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/compras/consultar')}>
          Volver al listado
        </button>
      </div>

      {avisoCatalogos && <div className="alert alert-warning" role="status">{avisoCatalogos}</div>}
      {error && <div className="alert alert-error" role="alert">{error}</div>}

      <form onSubmit={guardar}>
        <section className="card form-card compras-bloque">
          <h2 className="compras-titulo">Datos de la compra</h2>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="compra-proveedor">Proveedor *</label>
              <select
                id="compra-proveedor"
                name="idProveedor"
                value={formulario.idProveedor}
                onChange={cambiarCampo}
                disabled={guardando}
                required
              >
                <option value="">Seleccione un proveedor</option>
                {proveedores.map((proveedor) => (
                  <option key={proveedor.id_proveedor} value={proveedor.id_proveedor}>
                    {proveedor.nombre}
                  </option>
                ))}
              </select>
            </div>

            <div className="form-group">
              <label htmlFor="compra-fecha">Fecha *</label>
              <input
                id="compra-fecha"
                type="date"
                name="fecha"
                value={formulario.fecha}
                onChange={cambiarCampo}
                disabled={guardando}
                required
              />
            </div>

            <div className="form-group">
              <label htmlFor="compra-documento">Documento de referencia *</label>
              <input
                id="compra-documento"
                type="text"
                name="documentoRef"
                maxLength={50}
                placeholder="Factura, nota o recibo del proveedor"
                value={formulario.documentoRef}
                onChange={cambiarCampo}
                disabled={guardando}
                required
              />
            </div>

            <div className="form-group">
              <label htmlFor="compra-condicion">Condición de pago *</label>
              <select
                id="compra-condicion"
                value={formulario.condicionPago}
                onChange={cambiarCondicion}
                disabled={guardando}
              >
                <option value="Credito">Crédito (se paga después)</option>
                <option value="Contado" disabled={!puedePagar}>
                  Contado (se paga ahora)
                </option>
              </select>
            </div>

            {formulario.condicionPago === 'Contado' && (
              <>
                <div className="form-group">
                  <label htmlFor="compra-medio">Medio de pago *</label>
                  <select
                    id="compra-medio"
                    name="idMedioPago"
                    value={formulario.idMedioPago}
                    onChange={cambiarCampo}
                    disabled={guardando}
                    required
                  >
                    <option value="">Seleccione un medio</option>
                    {medios.map((medio) => (
                      <option key={medio.id_medio} value={medio.id_medio}>
                        {medio.nombre}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="form-group">
                  <label htmlFor="compra-referencia">
                    Referencia del pago {medioSeleccionado?.exige_referencia ? '*' : ''}
                  </label>
                  <input
                    id="compra-referencia"
                    type="text"
                    name="referenciaPago"
                    maxLength={60}
                    value={formulario.referenciaPago}
                    onChange={cambiarCampo}
                    disabled={guardando}
                  />
                </div>

                {requiereCaja && (
                  <div className="form-group form-group-full">
                    <p className={`compras-nota ${caja ? '' : 'compras-nota-error'}`}>
                      {caja
                        ? `Caja abierta: ${caja.caja} (sesión ${caja.id_sesion}). El egreso se registrará en esa caja.`
                        : 'No hay una caja abierta para este usuario: el pago en efectivo no se puede registrar.'}
                    </p>
                  </div>
                )}
              </>
            )}
          </div>
        </section>

        <section className="card compras-bloque">
          <div className="compras-bloque-header">
            <h2 className="compras-titulo">Productos</h2>
            <button type="button" className="btn btn-outline btn-small" onClick={agregarLinea} disabled={guardando}>
              Agregar línea
            </button>
          </div>

          <div className="table-scroll">
            <table className="data-table compras-lineas">
              <thead>
                <tr>
                  <th scope="col">Producto</th>
                  <th scope="col">Cantidad</th>
                  <th scope="col">Costo unitario (Bs)</th>
                  <th scope="col">Destino</th>
                  <th scope="col" className="compras-num">Subtotal</th>
                  <th scope="col"> </th>
                </tr>
              </thead>
              <tbody>
                {lineas.map((linea) => {
                  const detalle = detallesProducto[linea.idProducto]
                  return (
                    <tr key={linea.key}>
                      <td>
                        <select
                          aria-label="Producto"
                          value={linea.idProducto}
                          onChange={(event) => seleccionarProducto(linea.key, event.target.value)}
                          disabled={guardando}
                        >
                          <option value="">Seleccione un producto</option>
                          {productos.map((producto) => (
                            <option key={producto.id_producto} value={producto.id_producto}>
                              {producto.nombre}
                              {producto.presentacion ? ` — ${producto.presentacion}` : ''}
                            </option>
                          ))}
                        </select>
                        {detalle?.controla_lote === true && (
                          <span className="compras-etiqueta">Controla lote</span>
                        )}
                      </td>
                      <td>
                        <input
                          aria-label="Cantidad"
                          type="number"
                          min={1}
                          step={1}
                          value={linea.cantidad}
                          onChange={(event) => cambiarLinea(linea.key, 'cantidad', event.target.value)}
                          disabled={guardando}
                        />
                      </td>
                      <td>
                        <input
                          aria-label="Costo unitario"
                          type="number"
                          min={0}
                          step="0.0001"
                          value={linea.costoUnitario}
                          onChange={(event) => cambiarLinea(linea.key, 'costoUnitario', event.target.value)}
                          disabled={guardando}
                        />
                      </td>
                      <td>
                        <select
                          aria-label="Destino"
                          value={linea.destino}
                          onChange={(event) => cambiarLinea(linea.key, 'destino', event.target.value)}
                          disabled={guardando}
                        >
                          {DESTINOS.map((destino) => (
                            <option key={destino.valor} value={destino.valor}>
                              {destino.etiqueta}
                            </option>
                          ))}
                        </select>
                      </td>
                      <td className="compras-num">
                        {formatoMoneda.format(numero(linea.cantidad) * numero(linea.costoUnitario))}
                      </td>
                      <td>
                        <button
                          type="button"
                          className="btn btn-outline btn-small"
                          onClick={() => quitarLinea(linea.key)}
                          disabled={guardando || lineas.length === 1}
                        >
                          Quitar
                        </button>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>

          <div className="compras-resumen">
            <span>Total de la compra</span>
            <strong>{formatoMoneda.format(total)}</strong>
          </div>
        </section>

        <div className="compras-acciones">
          <button type="button" className="btn btn-outline" onClick={() => navigate(-1)} disabled={guardando}>
            Cancelar
          </button>
          <button type="submit" className="btn btn-primary" disabled={guardando}>
            {guardando ? 'Guardando...' : 'Registrar compra'}
          </button>
        </div>
      </form>

      <p className="compras-nota">
        Fecha de hoy: {formatearFecha(hoyISO())}. El total y el saldo los calcula la base de datos.
      </p>
    </div>
  )
}
