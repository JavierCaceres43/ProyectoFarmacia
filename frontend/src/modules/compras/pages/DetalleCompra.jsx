import { useEffect, useState } from 'react'
import { useLocation, useNavigate, useParams } from 'react-router-dom'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { listarProveedores } from '../../proveedores-clientes/services/proveedoresClientesService.js'
import {
  cambiarDestino,
  confirmarRecepcion,
  distribuirCosto,
  listarLotes,
  listarMediosPago,
  obtenerCajaAbierta,
  obtenerCompra,
  pagarCosto,
  registrarCosto,
  registrarDevolucion,
  registrarPago,
  registrarRecepcion,
} from '../services/comprasService.js'
import { claseEstado, formatearFecha, formatoMoneda, hoyISO, numero } from '../utils.js'
import '../compras.css'

const DESTINOS = ['Mercaderia', 'Suministro', 'Gasto', 'BienDurable']
const COMPENSACIONES = ['Reembolso', 'NotaCredito', 'Reposicion']

function Datos({ etiqueta, valor }) {
  return (
    <div className="compras-dato">
      <span>{etiqueta}</span>
      <strong>{valor ?? '—'}</strong>
    </div>
  )
}

export default function DetalleCompra() {
  const { id } = useParams()
  const location = useLocation()
  const navigate = useNavigate()
  const { tienePermiso } = useAuth()

  const [seccion, setSeccion] = useState(location.hash.replace('#', '') || '')
  const [detalle, setDetalle] = useState(null)
  const [medios, setMedios] = useState([])
  const [proveedores, setProveedores] = useState([])
  const [caja, setCaja] = useState(null)
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [guardando, setGuardando] = useState('')

  const [costo, setCosto] = useState({
    tipo: 'Flete', importe: '', fecha: hoyISO(), cobrado_por: 'Proveedor',
    id_proveedor: '', id_medio: '', respaldo: '',
  })
  const [pago, setPago] = useState({ monto: '', fecha: hoyISO(), id_medio: '', referencia: '' })
  const [pagoCosto, setPagoCosto] = useState(null)
  const [recepcion, setRecepcion] = useState({ fecha: hoyISO(), lineas: [] })
  const [idRecepcionNueva, setIdRecepcionNueva] = useState(null)
  const [devolucion, setDevolucion] = useState({
    idProducto: '',
    idLote: '',
    cantidad: '1',
    motivo: '',
    compensacion: 'Reembolso',
    fecha: hoyISO(),
  })
  const [lotes, setLotes] = useState([])

  async function recargar() {
    const data = await obtenerCompra(id)
    setDetalle(data)
    return data
  }

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    Promise.allSettled([
      recargar(),
      listarMediosPago(),
      obtenerCajaAbierta(),
      listarProveedores({ pagina: 1, tamano: 100 }),
    ]).then(([resDetalle, resMedios, resCaja, resProveedores]) => {
        if (!activo) return
        if (resDetalle.status === 'fulfilled') {
          const data = resDetalle.value
          if (!data?.compra) {
            setError('No se encontró la compra solicitada.')
          } else {
            setDetalle(data)
            setRecepcion({
              fecha: hoyISO(),
              lineas: (data.lineas || []).map((linea) => ({
                id_detalle: linea.id_detalle,
                producto: linea.producto,
                cantidad: Math.max(0, numero(linea.cantidad) - numero(linea.cantidad_recibida)),
                cant_danada: '0',
                numero_lote: '',
                fecha_vencimiento: '',
                controla_lote: !!linea.controla_lote,
                destino: linea.destino,
              })),
            })
          }
        } else {
          setError(resDetalle.reason?.message || 'No se pudo cargar la compra.')
        }
        if (resMedios.status === 'fulfilled') setMedios(Array.isArray(resMedios.value) ? resMedios.value : [])
        if (resCaja.status === 'fulfilled') setCaja(resCaja.value || null)
        if (resProveedores.status === 'fulfilled') {
          setProveedores(Array.isArray(resProveedores.value?.items) ? resProveedores.value.items : [])
        }
        setCargando(false)
      },
    )
    return () => {
      activo = false
    }
  }, [id])

  function medioEsEfectivo(idMedio) {
    const medio = medios.find((m) => String(m.id_medio) === String(idMedio))
    return medio?.tipo === 'Efectivo'
  }

  function datosPago(forma) {
    const datos = {
      monto: numero(forma.monto),
      fecha: forma.fecha,
      id_medio: Number(forma.id_medio),
    }
    if (forma.referencia?.trim()) datos.referencia = forma.referencia.trim()
    if (medioEsEfectivo(forma.id_medio) && caja) datos.id_sesion = caja.id_sesion
    return datos
  }

  async function ejecutar(clave, fn, mensaje) {
    if (guardando) return
    setGuardando(clave)
    setError('')
    setAviso('')
    try {
      await fn()
      await recargar()
    } catch (err) {
      setError(err?.message || 'No se pudo completar la operación.')
    } finally {
      setGuardando('')
    }
  }

  function guardarDestino(linea, destino) {
    ejecutar(`destino-${linea.id_detalle}`, () => cambiarDestino(id, linea.id_detalle, destino), '')
  }

  function guardarCosto(event) {
    event.preventDefault()
    if (costo.cobrado_por === 'Tercero' && !costo.id_proveedor) {
      setError('Seleccione la empresa que cobra el costo.')
      return
    }
    if (costo.cobrado_por === 'Propio' && !costo.id_medio) {
      setError('Seleccione el medio con el que se pagó el costo.')
      return
    }
    const datos = {
      tipo: costo.tipo.trim(),
      importe: numero(costo.importe),
      fecha: costo.fecha,
      cobrado_por: costo.cobrado_por,
    }
    if (costo.cobrado_por === 'Tercero') datos.id_proveedor = Number(costo.id_proveedor)
    if (costo.cobrado_por === 'Propio') {
      datos.id_medio = Number(costo.id_medio)
      if (costo.respaldo.trim()) datos.respaldo = costo.respaldo.trim()
      if (medioEsEfectivo(costo.id_medio) && caja) datos.id_sesion = caja.id_sesion
    }
    ejecutar('costo', () => registrarCosto(id, datos))
    setCosto((actual) => ({ ...actual, importe: '', respaldo: '' }))
  }

  function guardarPagoCosto(event) {
    event.preventDefault()
    if (!pagoCosto) return
    const datos = {
      monto: numero(pagoCosto.monto),
      fecha: pagoCosto.fecha,
      id_medio: Number(pagoCosto.id_medio),
    }
    if (pagoCosto.referencia.trim()) datos.referencia = pagoCosto.referencia.trim()
    if (medioEsEfectivo(pagoCosto.id_medio) && caja) datos.id_sesion = caja.id_sesion
    ejecutar(`pago-costo-${pagoCosto.id_costo}`, () => pagarCosto(pagoCosto.id_costo, datos))
    setPagoCosto(null)
  }

  function guardarPago(event) {
    event.preventDefault()
    ejecutar('pago', () => registrarPago(id, datosPago(pago)))
    setPago((actual) => ({ ...actual, monto: '', referencia: '' }))
  }

  function guardarRecepcion(event) {
    event.preventDefault()
    const lineas = recepcion.lineas
      .filter((linea) => numero(linea.cantidad) > 0 || numero(linea.cant_danada) > 0)
      .map((linea) => ({
        id_detalle_compra: linea.id_detalle,
        cant_recibida: numero(linea.cantidad) + numero(linea.cant_danada),
        cant_danada: numero(linea.cant_danada),
        numero_lote: linea.controla_lote ? linea.numero_lote.trim() || null : null,
        fecha_vencimiento: linea.controla_lote ? linea.fecha_vencimiento || null : null,
      }))
    if (lineas.length === 0) {
      setError('Indique al menos una cantidad recibida o dañada.')
      return
    }
    ejecutar('recepcion', async () => {
      const creada = await registrarRecepcion(id, { fecha: recepcion.fecha, detalle: lineas })
      setIdRecepcionNueva(creada?.id_recepcion ?? null)
      setAviso('Recepción guardada como pendiente. Confírmela para crear los lotes y actualizar el stock.')
    })
  }

  function confirmar(idRecepcion) {
    ejecutar(`confirmar-${idRecepcion}`, async () => {
      const resultado = await confirmarRecepcion(idRecepcion)
      const alertas = resultado?.filter((fila) => fila.aviso || fila.advertencia) || []
      if (alertas.length) {
        setAviso('Recepción confirmada. Revise las advertencias de precios devueltas por la base de datos.')
      }
      setIdRecepcionNueva(null)
    })
  }

  function guardarDevolucion(event) {
    event.preventDefault()
    ejecutar('devolucion', () =>
      registrarDevolucion(id, {
        fecha: devolucion.fecha,
        motivo: devolucion.motivo.trim(),
        compensacion: devolucion.compensacion,
        detalle: [{ id_lote: Number(devolucion.idLote), cantidad: numero(devolucion.cantidad) }],
      }),
    )
  }

  async function cargarLotes(idProducto) {
    setDevolucion((actual) => ({ ...actual, idProducto, idLote: '' }))
    setLotes([])
    if (!idProducto) return
    try {
      const data = await listarLotes(idProducto, false)
      setLotes(Array.isArray(data) ? data : [])
    } catch {
      setLotes([])
      setAviso('No se pudieron cargar los lotes. Verifique que tenga permiso de inventario.')
    }
  }

  if (cargando) {
    return <div className="module-page"><div className="loading-state" role="status">Cargando compra...</div></div>
  }

  if (error && !detalle?.compra) {
    return (
      <div className="module-page">
        <div className="alert alert-error" role="alert">{error}</div>
        <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/compras/consultar')}>
          Volver al listado
        </button>
      </div>
    )
  }

  const compra = detalle?.compra || {}
  const lineas = detalle?.lineas || []
  const costos = detalle?.costos || []
  const pagos = detalle?.pagos || []
  const recepciones = detalle?.recepciones || []

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Compras y gastos</p>
          <h1>Compra N.º {compra.id_compra}</h1>
          <p className="module-subtitle">{compra.proveedor} · {compra.documento_ref}</p>
        </div>
        <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/compras/consultar')}>
          Volver al listado
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {aviso && <div className="compras-alerta" role="status">{aviso}</div>}

      <section className="card form-card compras-bloque">
        <h2 className="compras-titulo">Resumen</h2>
        <div className="compras-grid" style={{ marginTop: 12 }}>
          <Datos etiqueta="Estado" valor={<span className={claseEstado(compra.estado)}>{compra.estado}</span>} />
          <Datos etiqueta="Fecha" valor={formatearFecha(compra.fecha)} />
          <Datos etiqueta="Condición" valor={compra.condicion_pago} />
          <Datos etiqueta="Total" valor={formatoMoneda.format(numero(compra.total))} />
          <Datos etiqueta="Saldo por pagar" valor={formatoMoneda.format(numero(compra.saldo_por_pagar))} />
          <Datos etiqueta="Vencimiento" valor={formatearFecha(compra.fecha_vencimiento)} />
        </div>
      </section>

      <section className="card table-card compras-bloque">
        <div className="table-scroll">
          <table className="data-table">
            <caption className="module-sr-only">Productos de la compra</caption>
            <thead>
              <tr>
                <th scope="col">Producto</th>
                <th scope="col" className="compras-num">Cantidad</th>
                <th scope="col" className="compras-num">Recibido</th>
                <th scope="col" className="compras-num">Costo</th>
                <th scope="col">Destino</th>
                <th scope="col" className="compras-num">Subtotal</th>
              </tr>
            </thead>
            <tbody>
              {lineas.map((linea) => (
                <tr key={linea.id_detalle}>
                  <td>{linea.producto}</td>
                  <td className="compras-num">{linea.cantidad}</td>
                  <td className="compras-num">{numero(linea.cantidad_recibida)}</td>
                  <td className="compras-num">{formatoMoneda.format(numero(linea.costo_ajustado))}</td>
                  <td>
                    {compra.estado === 'Registrada' && tienePermiso('COMPRAS_REGISTRAR') ? (
                      <select
                        aria-label={`Destino de ${linea.producto}`}
                        value={linea.destino}
                        onChange={(event) => guardarDestino(linea, event.target.value)}
                        disabled={!!guardando}
                      >
                        {DESTINOS.map((destino) => <option key={destino} value={destino}>{destino}</option>)}
                      </select>
                    ) : (
                      linea.destino
                    )}
                  </td>
                  <td className="compras-num">
                    {formatoMoneda.format(numero(linea.cantidad) * numero(linea.costo_ajustado))}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      <div className="compras-acciones">
        {['costos', 'recepcion', 'pagos', 'devolucion'].map((clave) => (
          <button
            key={clave}
            type="button"
            className={`btn ${seccion === clave ? 'btn-primary' : 'btn-outline'} btn-small`}
            onClick={() => setSeccion(clave)}
          >
            {clave === 'costos' ? 'Costos adicionales' : clave === 'recepcion' ? 'Recepción' : clave === 'pagos' ? 'Pagos' : 'Devolución'}
          </button>
        ))}
      </div>

      {seccion === 'costos' && (
        <section className="card form-card compras-bloque">
          <h2 className="compras-titulo">Costos adicionales</h2>
          {tienePermiso('COMPRAS_REGISTRAR') && (
            <form onSubmit={guardarCosto}>
              <div className="form-grid" style={{ marginTop: 12 }}>
                <div className="form-group">
                  <label htmlFor="costo-tipo">Tipo de costo</label>
                  <input id="costo-tipo" required maxLength={50} value={costo.tipo} onChange={(e) => setCosto({ ...costo, tipo: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="costo-importe">Importe (Bs)</label>
                  <input id="costo-importe" type="number" min="0.01" step="0.01" required value={costo.importe} onChange={(e) => setCosto({ ...costo, importe: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="costo-fecha">Fecha</label>
                  <input id="costo-fecha" type="date" required value={costo.fecha} onChange={(e) => setCosto({ ...costo, fecha: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="costo-cobrado">Cobrado por</label>
                  <select id="costo-cobrado" value={costo.cobrado_por} onChange={(e) => setCosto({ ...costo, cobrado_por: e.target.value })}>
                    <option value="Proveedor">Proveedor</option>
                    <option value="Tercero">Tercero (transportista)</option>
                    <option value="Propio">La farmacia</option>
                  </select>
                </div>
                {costo.cobrado_por === 'Tercero' && (
                  <div className="form-group">
                    <label htmlFor="costo-empresa">Empresa que cobra *</label>
                    <select id="costo-empresa" value={costo.id_proveedor} onChange={(e) => setCosto({ ...costo, id_proveedor: e.target.value })}>
                      <option value="">Seleccione un proveedor</option>
                      {proveedores.map((proveedor) => (
                        <option key={proveedor.id_proveedor} value={proveedor.id_proveedor}>{proveedor.nombre}</option>
                      ))}
                    </select>
                  </div>
                )}
                {costo.cobrado_por === 'Propio' && (
                  <>
                    <div className="form-group">
                      <label htmlFor="costo-medio">Medio de pago *</label>
                      <select id="costo-medio" value={costo.id_medio} onChange={(e) => setCosto({ ...costo, id_medio: e.target.value })}>
                        <option value="">Seleccione un medio</option>
                        {medios.map((medioItem) => (
                          <option key={medioItem.id_medio} value={medioItem.id_medio}>{medioItem.nombre}</option>
                        ))}
                      </select>
                    </div>
                    <div className="form-group">
                      <label htmlFor="costo-respaldo">Respaldo o referencia</label>
                      <input id="costo-respaldo" maxLength={100} value={costo.respaldo} onChange={(e) => setCosto({ ...costo, respaldo: e.target.value })} />
                    </div>
                    {medioEsEfectivo(costo.id_medio) && !caja && (
                      <p className="compras-nota compras-nota-error">El pago en efectivo requiere una caja abierta.</p>
                    )}
                  </>
                )}
              </div>
              <div className="compras-panel-acciones">
                <button type="submit" className="btn btn-primary btn-small" disabled={!!guardando}>Agregar costo</button>
              </div>
            </form>
          )}

          {costos.length === 0 ? (
            <p className="compras-nota">No hay costos adicionales registrados.</p>
          ) : (
            <div className="table-scroll" style={{ marginTop: 14 }}>
              <table className="data-table">
                <thead>
                  <tr>
                    <th scope="col">Tipo</th>
                    <th scope="col">Fecha</th>
                    <th scope="col" className="compras-num">Importe</th>
                    <th scope="col">Cobrado por</th>
                    <th scope="col">Distribuido</th>
                    <th scope="col">Acciones</th>
                  </tr>
                </thead>
                <tbody>
                  {costos.map((costoItem) => (
                    <tr key={costoItem.id_costo}>
                      <td>{costoItem.tipo}</td>
                      <td>{formatearFecha(costoItem.fecha)}</td>
                      <td className="compras-num">{formatoMoneda.format(numero(costoItem.importe))}</td>
                      <td>{costoItem.cobrado_por}{costoItem.empresa ? ` · ${costoItem.empresa}` : ''}</td>
                      <td>{costoItem.distribuido ? 'Sí' : 'No'}</td>
                      <td className="cell-actions">
                        {!costoItem.distribuido && tienePermiso('COMPRAS_REGISTRAR') && (
                          <button
                            type="button"
                            className="btn btn-outline btn-small"
                            disabled={!!guardando}
                            onClick={() => ejecutar(`dist-${costoItem.id_costo}`, () => distribuirCosto(costoItem.id_costo, 'Valor'))}
                          >
                            Distribuir por valor
                          </button>
                        )}
                        {tienePermiso('COMPRAS_PAGAR') && numero(costoItem.saldo_por_pagar) > 0 && (
                          <button
                            type="button"
                            className="btn btn-outline btn-small"
                            disabled={!!guardando}
                            onClick={() => setPagoCosto({
                              id_costo: costoItem.id_costo,
                              saldo: numero(costoItem.saldo_por_pagar),
                              monto: String(numero(costoItem.saldo_por_pagar)),
                              fecha: hoyISO(),
                              id_medio: String(medios.find((m) => m.tipo !== 'Efectivo')?.id_medio || medios[0]?.id_medio || ''),
                              referencia: '',
                            })}
                          >
                            Pagar {formatoMoneda.format(numero(costoItem.saldo_por_pagar))}
                          </button>
                        )}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {pagoCosto && (
            <form className="compras-panel" onSubmit={guardarPagoCosto}>
              <h3>Pagar costo adicional N.º {pagoCosto.id_costo} · saldo {formatoMoneda.format(pagoCosto.saldo)}</h3>
              <div className="form-grid">
                <div className="form-group">
                  <label htmlFor="pc-monto">Monto (Bs)</label>
                  <input id="pc-monto" type="number" min="0.01" max={pagoCosto.saldo} step="0.01" required value={pagoCosto.monto} onChange={(e) => setPagoCosto({ ...pagoCosto, monto: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="pc-fecha">Fecha</label>
                  <input id="pc-fecha" type="date" required value={pagoCosto.fecha} onChange={(e) => setPagoCosto({ ...pagoCosto, fecha: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="pc-medio">Medio de pago</label>
                  <select id="pc-medio" required value={pagoCosto.id_medio} onChange={(e) => setPagoCosto({ ...pagoCosto, id_medio: e.target.value })}>
                    <option value="">Seleccione un medio</option>
                    {medios.map((medioItem) => (
                      <option key={medioItem.id_medio} value={medioItem.id_medio}>{medioItem.nombre}</option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="pc-referencia">Referencia</label>
                  <input id="pc-referencia" maxLength={60} value={pagoCosto.referencia} onChange={(e) => setPagoCosto({ ...pagoCosto, referencia: e.target.value })} />
                </div>
              </div>
              <div className="compras-panel-acciones">
                <button type="submit" className="btn btn-primary btn-small" disabled={!!guardando}>Registrar pago</button>
                <button type="button" className="btn btn-outline btn-small" onClick={() => setPagoCosto(null)}>Cancelar</button>
              </div>
            </form>
          )}
        </section>
      )}

      {seccion === 'recepcion' && (
        <section className="card form-card compras-bloque" style={{ maxWidth: 900 }}>
          <h2 className="compras-titulo">Recepción de mercadería</h2>
          {(['Registrada', 'Recibida parcial'].includes(compra.estado) && tienePermiso('RECEPCION_REGISTRAR')) ? (
            <form onSubmit={guardarRecepcion}>
              <div className="table-scroll" style={{ marginTop: 12 }}>
                <table className="data-table">
                  <thead>
                    <tr>
                      <th scope="col">Producto</th>
                      <th scope="col">A recibir</th>
                      <th scope="col">Dañados</th>
                      <th scope="col">N.º de lote</th>
                      <th scope="col">Vencimiento</th>
                    </tr>
                  </thead>
                  <tbody>
                    {recepcion.lineas.map((linea, indice) => (
                      <tr key={linea.id_detalle}>
                        <td>
                          {linea.producto}
                          <input type="hidden" value={linea.id_detalle} />
                          {linea.destino !== 'Mercaderia' && <span className="compras-etiqueta">No genera lote</span>}
                        </td>
                        <td>
                          <input
                            aria-label={`Recibir ${linea.producto}`}
                            type="number" min="0" step="1" value={linea.cantidad}
                            style={{ minWidth: 80 }}
                            onChange={(e) => setRecepcion((actual) => ({
                              ...actual,
                              lineas: actual.lineas.map((l, i) => i === indice ? { ...l, cantidad: e.target.value } : l),
                            }))}
                            disabled={linea.destino !== 'Mercaderia'}
                          />
                        </td>
                        <td>
                          <input
                            aria-label={`Dañados de ${linea.producto}`}
                            type="number" min="0" step="1" value={linea.cant_danada}
                            style={{ minWidth: 80 }}
                            onChange={(e) => setRecepcion((actual) => ({
                              ...actual,
                              lineas: actual.lineas.map((l, i) => i === indice ? { ...l, cant_danada: e.target.value } : l),
                            }))}
                            disabled={linea.destino !== 'Mercaderia'}
                          />
                        </td>
                        <td>
                          <input
                            aria-label={`Lote de ${linea.producto}`}
                            maxLength={50} value={linea.numero_lote}
                            style={{ minWidth: 130 }}
                            onChange={(e) => setRecepcion((actual) => ({
                              ...actual,
                              lineas: actual.lineas.map((l, i) => i === indice ? { ...l, numero_lote: e.target.value } : l),
                            }))}
                            disabled={!linea.controla_lote || linea.destino !== 'Mercaderia'}
                          />
                        </td>
                        <td>
                          <input
                            aria-label={`Vencimiento de ${linea.producto}`}
                            type="date" value={linea.fecha_vencimiento}
                            onChange={(e) => setRecepcion((actual) => ({
                              ...actual,
                              lineas: actual.lineas.map((l, i) => i === indice ? { ...l, fecha_vencimiento: e.target.value } : l),
                            }))}
                            disabled={!linea.controla_lote || linea.destino !== 'Mercaderia'}
                          />
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
              <div className="form-grid" style={{ marginTop: 12, maxWidth: 260 }}>
                <div className="form-group">
                  <label htmlFor="recepcion-fecha">Fecha de recepción</label>
                  <input id="recepcion-fecha" type="date" required value={recepcion.fecha} onChange={(e) => setRecepcion({ ...recepcion, fecha: e.target.value })} />
                </div>
              </div>
              <div className="compras-panel-acciones">
                <button type="submit" className="btn btn-primary btn-small" disabled={!!guardando}>Guardar recepción</button>
              </div>
            </form>
          ) : (
            <p className="compras-nota">Esta compra ya no admite recepciones.</p>
          )}

          {idRecepcionNueva && tienePermiso('RECEPCION_REGISTRAR') && (
            <div className="compras-panel">
              <h3>Recepción N.º {idRecepcionNueva} pendiente</h3>
              <button type="button" className="btn btn-primary btn-small" disabled={!!guardando} onClick={() => confirmar(idRecepcionNueva)}>
                Confirmar y crear lotes
              </button>
            </div>
          )}

          {recepciones.length > 0 && (
            <div className="compras-panel">
              <h3>Historial de recepciones</h3>
              <table className="data-table">
                <thead><tr><th scope="col">N.º</th><th scope="col">Fecha</th><th scope="col">Estado</th><th scope="col">Acción</th></tr></thead>
                <tbody>
                  {recepciones.map((rec) => (
                    <tr key={rec.id_recepcion}>
                      <td>{rec.id_recepcion}</td>
                      <td>{formatearFecha(rec.fecha)}</td>
                      <td><span className={rec.estado === 'Confirmada' ? 'badge badge-success' : 'badge badge-warning'}>{rec.estado}</span></td>
                      <td>
                        {rec.estado === 'Pendiente' && tienePermiso('RECEPCION_REGISTRAR') && (
                          <button type="button" className="btn btn-outline btn-small" disabled={!!guardando} onClick={() => confirmar(rec.id_recepcion)}>
                            Confirmar
                          </button>
                        )}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}

      {seccion === 'pagos' && (
        <section className="card form-card compras-bloque">
          <h2 className="compras-titulo">Pagos al proveedor</h2>
          {tienePermiso('COMPRAS_PAGAR') && numero(compra.saldo_por_pagar) > 0 && (
            <form onSubmit={guardarPago}>
              <div className="form-grid" style={{ marginTop: 12 }}>
                <div className="form-group">
                  <label htmlFor="pago-monto">Monto (Bs)</label>
                  <input id="pago-monto" type="number" min="0.01" step="0.01" required value={pago.monto} onChange={(e) => setPago({ ...pago, monto: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="pago-fecha">Fecha</label>
                  <input id="pago-fecha" type="date" required value={pago.fecha} onChange={(e) => setPago({ ...pago, fecha: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="pago-medio">Medio de pago</label>
                  <select id="pago-medio" required value={pago.id_medio} onChange={(e) => setPago({ ...pago, id_medio: e.target.value })}>
                    <option value="">Seleccione un medio</option>
                    {medios.map((medio) => <option key={medio.id_medio} value={medio.id_medio}>{medio.nombre}</option>)}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="pago-referencia">Referencia</label>
                  <input id="pago-referencia" maxLength={60} value={pago.referencia} onChange={(e) => setPago({ ...pago, referencia: e.target.value })} />
                </div>
              </div>
              {medioEsEfectivo(pago.id_medio) && !caja && (
                <p className="compras-nota compras-nota-error">El pago en efectivo requiere una caja abierta.</p>
              )}
              <div className="compras-panel-acciones">
                <button type="submit" className="btn btn-primary btn-small" disabled={!!guardando || (medioEsEfectivo(pago.id_medio) && !caja)}>
                  Registrar pago
                </button>
              </div>
            </form>
          )}
          <div className="compras-panel">
            <h3>Pagos registrados</h3>
            {pagos.length === 0 ? (
              <p className="compras-nota">Todavía no hay pagos.</p>
            ) : (
              <table className="data-table">
                <thead><tr><th scope="col">N.º</th><th scope="col">Fecha</th><th scope="col">Medio</th><th scope="col">Referencia</th><th scope="col" className="compras-num">Monto</th></tr></thead>
                <tbody>
                  {pagos.map((pagoItem) => (
                    <tr key={pagoItem.id_pago}>
                      <td>{pagoItem.id_pago}</td>
                      <td>{formatearFecha(pagoItem.fecha)}</td>
                      <td>{pagoItem.medio}</td>
                      <td>{pagoItem.referencia || '—'}</td>
                      <td className="compras-num">{formatoMoneda.format(numero(pagoItem.monto))}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </section>
      )}

      {seccion === 'devolucion' && (
        <section className="card form-card compras-bloque">
          <h2 className="compras-titulo">Devolución al proveedor</h2>
          {['Recibida', 'Recibida parcial'].includes(compra.estado) && tienePermiso('COMPRAS_REGISTRAR') ? (
            <form onSubmit={guardarDevolucion}>
              <div className="form-grid" style={{ marginTop: 12 }}>
                <div className="form-group">
                  <label htmlFor="dev-producto">Producto</label>
                  <select id="dev-producto" required value={devolucion.idProducto} onChange={(e) => cargarLotes(e.target.value)}>
                    <option value="">Seleccione un producto</option>
                    {lineas.map((linea) => <option key={linea.id_detalle} value={linea.id_producto}>{linea.producto}</option>)}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="dev-lote">Lote</label>
                  <select id="dev-lote" required value={devolucion.idLote} onChange={(e) => setDevolucion({ ...devolucion, idLote: e.target.value })} disabled={!devolucion.idProducto}>
                    <option value="">Seleccione un lote</option>
                    {lotes.map((lote) => (
                      <option key={lote.id_lote} value={lote.id_lote}>
                        {lote.numero_lote} · {numero(lote.disponible)} disponibles
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="dev-cantidad">Cantidad</label>
                  <input id="dev-cantidad" type="number" min="1" step="1" required value={devolucion.cantidad} onChange={(e) => setDevolucion({ ...devolucion, cantidad: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="dev-compensacion">Compensación</label>
                  <select id="dev-compensacion" value={devolucion.compensacion} onChange={(e) => setDevolucion({ ...devolucion, compensacion: e.target.value })}>
                    {COMPENSACIONES.map((opcion) => <option key={opcion} value={opcion}>{opcion}</option>)}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="dev-fecha">Fecha</label>
                  <input id="dev-fecha" type="date" required value={devolucion.fecha} onChange={(e) => setDevolucion({ ...devolucion, fecha: e.target.value })} />
                </div>
                <div className="form-group form-group-full">
                  <label htmlFor="dev-motivo">Motivo</label>
                  <input id="dev-motivo" maxLength={200} required value={devolucion.motivo} onChange={(e) => setDevolucion({ ...devolucion, motivo: e.target.value })} />
                </div>
              </div>
              <div className="compras-panel-acciones">
                <button type="submit" className="btn btn-primary btn-small" disabled={!!guardando}>Registrar devolución</button>
              </div>
            </form>
          ) : (
            <p className="compras-nota">La compra debe estar recibida para poder devolver mercadería.</p>
          )}
        </section>
      )}
    </div>
  )
}
