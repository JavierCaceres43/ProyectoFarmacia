import { useEffect, useMemo, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  cancelarVenta,
  confirmarVenta,
  listarClientes,
  listarVentas,
  obtenerComprobante,
  revertirCobro,
} from '../services/ventasService.js'
import {
  ConfirmDialog,
  EstadoBadge,
  Money,
  ResumenCard,
  SeccionVacia,
  formatoBs,
} from '../components/VentasUI.jsx'

const POR_PAGINA = 10

function rangoDias(dias) {
  if (!dias) return { desde: '', hasta: '' }
  const hoy = new Date()
  const desde = new Date(hoy)
  desde.setDate(hoy.getDate() - dias + 1)
  const aISO = (d) => d.toISOString().slice(0, 10)
  return { desde: aISO(desde), hasta: aISO(hoy) }
}

export default function ListarVentas() {
  const navigate = useNavigate()
  const location = useLocation()
  const { tienePermiso } = useAuth()
  const [ventas, setVentas] = useState([])
  const [clientes, setClientes] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [filtros, setFiltros] = useState({ desde: '', hasta: '', estado: '', id_cliente: '' })
  const [rango, setRango] = useState(0)
  const [busqueda, setBusqueda] = useState('')
  const [orden, setOrden] = useState({ clave: 'fecha', dir: -1 })
  const [pagina, setPagina] = useState(1)
  const [comprobante, setComprobante] = useState(null)
  const [idComprobante, setIdComprobante] = useState(null)
  const [motivoReversion, setMotivoReversion] = useState('')
  const [confirmacion, setConfirmacion] = useState(null)

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarVentas(filtros)
      setVentas(Array.isArray(datos) ? datos : [])
      setPagina(1)
    } catch (err) {
      setError(err.message || 'No se pudieron cargar las ventas.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [])
  useEffect(() => { if (location.state?.recargar) cargar() }, [location.state])
  useEffect(() => {
    listarClientes()
      .then((datos) => setClientes(Array.isArray(datos) ? datos : []))
      .catch(() => setClientes([]))
  }, [])

  const cambiarFiltro = (e) => {
    const { name, value } = e.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  const aplicarRango = (dias) => {
    setRango(dias)
    setFiltros((actual) => ({ ...actual, ...rangoDias(dias) }))
  }

  const resumen = useMemo(() => {
    const confirmadas = ventas.filter((v) => v.estado === 'Confirmada')
    return {
      total: ventas.length,
      confirmadas: confirmadas.length,
      pendientes: ventas.filter((v) => v.estado === 'Pendiente').length,
      anuladas: ventas.filter((v) => v.estado === 'Anulada').length,
      monto: confirmadas.reduce((suma, v) => suma + Number(v.total || 0), 0),
    }
  }, [ventas])

  const filtradas = useMemo(() => {
    const texto = busqueda.trim().toLowerCase()
    const lista = ventas.filter((v) => {
      if (!texto) return true
      return String(v.id_venta).includes(texto)
        || String(v.usuario || '').toLowerCase().includes(texto)
        || String(v.cliente || '').toLowerCase().includes(texto)
    })
    return [...lista].sort((a, b) => {
      const va = a[orden.clave]
      const vb = b[orden.clave]
      if (orden.clave === 'total') return (Number(va) - Number(vb)) * orden.dir
      return String(va || '').localeCompare(String(vb || '')) * orden.dir
    })
  }, [ventas, busqueda, orden])

  const totalPaginas = Math.max(1, Math.ceil(filtradas.length / POR_PAGINA))
  const paginaActual = Math.min(pagina, totalPaginas)
  const visibles = filtradas.slice((paginaActual - 1) * POR_PAGINA, paginaActual * POR_PAGINA)

  const alternarOrden = (clave) => {
    setOrden((actual) => actual.clave === clave
      ? { clave, dir: actual.dir * -1 }
      : { clave, dir: 1 })
  }

  const ejecutar = async (accion, id, mensaje) => {
    setError('')
    setAviso('')
    try {
      await accion(id)
      setAviso(mensaje)
      setConfirmacion(null)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo completar la acción.')
      setConfirmacion(null)
    }
  }

  const verComprobante = async (id) => {
    setError('')
    setIdComprobante(id)
    setComprobante(null)
    setMotivoReversion('')
    try {
      setComprobante(await obtenerComprobante(id))
    } catch (err) {
      setError(err.message || 'No se pudo cargar el comprobante.')
    }
  }

  const revertir = async (idCobro) => {
    setError('')
    if (!motivoReversion.trim()) {
      setError('Escriba el motivo antes de revertir el cobro.')
      return
    }
    try {
      await revertirCobro(idCobro, motivoReversion.trim())
      setAviso(`Cobro ${idCobro} revertido y registrado en el historial.`)
      setComprobante(await obtenerComprobante(idComprobante))
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo revertir el cobro.')
    }
  }

  const exportarCSV = () => {
    const columnas = ['id_venta', 'fecha', 'usuario', 'cliente', 'condicion', 'total', 'estado']
    const esc = (valor) => `"${String(valor ?? '').replace(/"/g, '""')}"`
    const filas = [columnas.join(','), ...filtradas.map((v) => columnas.map((c) => esc(v[c])).join(','))]
    const blob = new Blob(['\ufeff' + filas.join('\n')], { type: 'text/csv;charset=utf-8;' })
    const url = URL.createObjectURL(blob)
    const enlace = document.createElement('a')
    enlace.href = url
    enlace.download = `ventas_${new Date().toISOString().slice(0, 10)}.csv`
    enlace.click()
    URL.revokeObjectURL(url)
  }

  const pedirConfirmacion = (config) => setConfirmacion(config)
  const cobros = comprobante?.cobros || []
  const cabecera = comprobante?.cabecera
  const totalCobrado = cobros.reduce((suma, c) => suma + Number(c.monto || 0), 0)

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Listar ventas</h1>
          <p className="module-subtitle">Historial, filtros y gestiones de cada venta en un solo lugar.</p>
        </div>
      </div>

      <div className="ventas-resumen">
        <ResumenCard titulo="Ventas registradas" valor={resumen.total} detalle="En el periodo filtrado" />
        <ResumenCard titulo="Confirmadas" valor={resumen.confirmadas} detalle="Concluidas" tono="ok" />
        <ResumenCard titulo="Pendientes" valor={resumen.pendientes} detalle="Requieren cobro o confirmación" tono="aviso" />
        <ResumenCard titulo="Anuladas" valor={resumen.anuladas} detalle="Sin efecto en stock" tono="peligro" />
        <ResumenCard titulo="Monto confirmado" valor={formatoBs(resumen.monto)} detalle="Total de ventas confirmadas" tono="neutro" />
      </div>

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="desde">Desde</label>
            <input id="desde" name="desde" type="date" value={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="hasta">Hasta</label>
            <input id="hasta" name="hasta" type="date" value={filtros.hasta} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="estado">Estado</label>
            <select id="estado" name="estado" value={filtros.estado} onChange={cambiarFiltro}>
              <option value="">Todos</option>
              <option value="Pendiente">Pendiente</option>
              <option value="Confirmada">Confirmada</option>
              <option value="Anulada">Anulada</option>
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="id_cliente">Cliente</label>
            <select id="id_cliente" name="id_cliente" value={filtros.id_cliente} onChange={cambiarFiltro}>
              <option value="">Todos</option>
              {clientes.map((c) => (
                <option key={c.id_cliente} value={c.id_cliente}>{c.nombre}</option>
              ))}
            </select>
          </div>
          <div className="form-group ventas-busqueda">
            <label htmlFor="busqueda">Buscar</label>
            <input
              id="busqueda"
              type="search"
              placeholder="ID, vendedor o cliente"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
            />
          </div>
          <button type="button" className="btn btn-primary" onClick={cargar}>Buscar</button>
          <button type="button" className="btn btn-outline" onClick={exportarCSV} disabled={filtradas.length === 0}>
            Exportar CSV
          </button>
        </div>
        <div className="ventas-filtros-rapidos" style={{ marginTop: '8px' }}>
          {[[0, 'Todo'], [1, 'Hoy'], [7, '7 días'], [30, '30 días']].map(([dias, label]) => (
            <button
              key={dias}
              type="button"
              className={`btn btn-small ${rango === dias ? 'activo' : ''}`}
              onClick={() => aplicarRango(dias)}
            >
              {label}
            </button>
          ))}
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {aviso && <div className="alert alert-success" role="status">{aviso}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando ventas...</div>
      ) : visibles.length === 0 ? (
        <SeccionVacia titulo="Sin resultados" mensaje="Pruebe con otros filtros o registre una nueva venta." />
      ) : (
        <>
          <div className="table-card">
            <div className="table-scroll">
              <table className="data-table ventas-tabla">
                <thead>
                  <tr>
                    <th scope="col" className="ordenable" onClick={() => alternarOrden('id_venta')}>ID</th>
                    <th scope="col" className="ordenable" onClick={() => alternarOrden('fecha')}>Fecha</th>
                    <th scope="col">Vendedor</th>
                    <th scope="col">Cliente</th>
                    <th scope="col">Condición</th>
                    <th scope="col" className="ordenable numero" onClick={() => alternarOrden('total')}>Total</th>
                    <th scope="col">Estado</th>
                    <th scope="col">Acciones</th>
                  </tr>
                </thead>
                <tbody>
                  {visibles.map((venta) => (
                    <tr key={venta.id_venta}>
                      <td>#{venta.id_venta}</td>
                      <td>{venta.fecha ? new Date(venta.fecha).toLocaleString() : '—'}</td>
                      <td>{venta.usuario || '—'}</td>
                      <td>{venta.cliente || '—'}</td>
                      <td>{venta.condicion || '—'}</td>
                      <td className="numero"><Money valor={venta.total} /></td>
                      <td><EstadoBadge estado={venta.estado} /></td>
                      <td>
                        <div className="ventas-row-actions">
                          <button type="button" className="btn btn-small" onClick={() => verComprobante(venta.id_venta)}>
                            Comprobante
                          </button>
                          {venta.estado === 'Pendiente' && (
                            <>
                              <button
                                type="button"
                                className="btn btn-small btn-primary"
                                onClick={() => pedirConfirmacion({
                                  titulo: 'Confirmar venta',
                                  mensaje: `¿Confirmar la venta #${venta.id_venta}? Se descontará el stock y se generará el asiento.`,
                                  confirmLabel: 'Confirmar',
                                  accion: () => ejecutar(
                                    (id) => confirmarVenta(id, { a_credito: false }),
                                    venta.id_venta,
                                    `Venta ${venta.id_venta} confirmada.`,
                                  ),
                                })}
                              >
                                Confirmar
                              </button>
                              <button
                                type="button"
                                className="btn btn-small btn-danger"
                                onClick={() => pedirConfirmacion({
                                  titulo: 'Cancelar venta pendiente',
                                  mensaje: `¿Cancelar la venta #${venta.id_venta}? Se liberará el stock reservado.`,
                                  confirmLabel: 'Cancelar venta',
                                  peligro: true,
                                  accion: () => ejecutar(
                                    cancelarVenta,
                                    venta.id_venta,
                                    `Venta ${venta.id_venta} cancelada.`,
                                  ),
                                })}
                              >
                                Cancelar
                              </button>
                              <button
                                type="button"
                                className="btn btn-small"
                                onClick={() => navigate('/dashboard/ventas/cobros', { state: { id_venta: venta.id_venta } })}
                              >
                                Cobrar
                              </button>
                            </>
                          )}
                          {venta.estado === 'Confirmada' && (
                            <>
                              <button
                                type="button"
                                className="btn btn-small"
                                onClick={() => navigate('/dashboard/ventas/devoluciones', { state: { id_venta: venta.id_venta } })}
                              >
                                Devolver
                              </button>
                              {tienePermiso('VENTAS_ANULAR') && (
                                <button
                                  type="button"
                                  className="btn btn-small btn-danger"
                                  onClick={() => navigate('/dashboard/ventas/anulaciones', { state: { id_venta: venta.id_venta } })}
                                >
                                  Anular
                                </button>
                              )}
                            </>
                          )}
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
          <div className="ventas-paginacion">
            <button type="button" className="btn btn-small" disabled={paginaActual <= 1} onClick={() => setPagina(paginaActual - 1)}>
              Anterior
            </button>
            <span>Página {paginaActual} de {totalPaginas} · {filtradas.length} ventas</span>
            <button type="button" className="btn btn-small" disabled={paginaActual >= totalPaginas} onClick={() => setPagina(paginaActual + 1)}>
              Siguiente
            </button>
          </div>
        </>
      )}

      {confirmacion && (
        <ConfirmDialog
          titulo={confirmacion.titulo}
          mensaje={confirmacion.mensaje}
          confirmLabel={confirmacion.confirmLabel}
          peligro={confirmacion.peligro}
          onConfirm={confirmacion.accion}
          onCancel={() => setConfirmacion(null)}
        />
      )}

      {idComprobante && (
        <div className="ventas-modal" role="dialog" aria-modal="true" aria-label="Comprobante de venta">
          <div className="card">
            <div className="ventas-modal-header">
              <h2>Comprobante #{idComprobante}</h2>
              <div className="ventas-row-actions ventas-no-print">
                <button type="button" className="btn btn-small btn-outline" onClick={() => window.print()}>
                  Imprimir
                </button>
                <button type="button" className="btn btn-small" onClick={() => { setComprobante(null); setIdComprobante(null) }}>
                  Cerrar
                </button>
              </div>
            </div>
            {!comprobante ? (
              <div className="loading-state">Cargando comprobante...</div>
            ) : (
              <>
                <div className="comprobante-grid">
                  <section>
                    <h3>Cabecera</h3>
                    {cabecera ? (
                      <table className="data-table">
                        <tbody>
                          <tr><th scope="row">Estado</th><td><EstadoBadge estado={cabecera.estado} /></td></tr>
                          <tr><th scope="row">Fecha</th><td>{cabecera.fecha ? new Date(cabecera.fecha).toLocaleString() : '—'}</td></tr>
                          <tr><th scope="row">Cliente</th><td>{cabecera.cliente || '—'}</td></tr>
                          <tr><th scope="row">Atendido por</th><td>{cabecera.atendido_por || '—'}</td></tr>
                          <tr><th scope="row">Condición</th><td>{cabecera.condicion || '—'}</td></tr>
                        </tbody>
                      </table>
                    ) : <SeccionVacia titulo="Sin cabecera" mensaje="No se encontró la venta." />}
                  </section>
                  <section>
                    <h3>Líneas</h3>
                    {comprobante.lineas.length === 0 ? <SeccionVacia titulo="Sin líneas" mensaje="La venta no tiene productos." /> : (
                      <table className="data-table">
                        <thead><tr><th>Producto</th><th>Presentación</th><th>Cant.</th><th>Precio</th><th>Subtotal</th></tr></thead>
                        <tbody>
                          {comprobante.lineas.map((linea, i) => (
                            <tr key={i}>
                              <td>{linea.nombre}</td>
                              <td>{linea.presentacion || '—'}</td>
                              <td>{linea.cantidad}</td>
                              <td><Money valor={linea.precio_original} /></td>
                              <td><Money valor={linea.subtotal} /></td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    )}
                  </section>
                  <section>
                    <h3>Cobros</h3>
                    {cobros.length === 0 ? <SeccionVacia titulo="Sin cobros" mensaje="Registre un cobro para esta venta." /> : (
                      <table className="data-table">
                        <thead>
                          <tr>
                            <th>Medio</th><th>Monto</th><th>Referencia</th>
                            {cabecera?.estado === 'Pendiente' && <th className="ventas-no-print">Acción</th>}
                          </tr>
                        </thead>
                        <tbody>
                          {cobros.map((cobro, i) => (
                            <tr key={cobro.id_cobro || i}>
                              <td>{cobro.medio}</td>
                              <td><Money valor={cobro.monto} /></td>
                              <td>{cobro.referencia || '—'}</td>
                              {cabecera?.estado === 'Pendiente' && (
                                <td className="ventas-no-print">
                                  <button type="button" className="btn btn-small btn-danger" onClick={() => revertir(cobro.id_cobro)}>
                                    Revertir
                                  </button>
                                </td>
                              )}
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    )}
                    {cabecera?.estado === 'Pendiente' && cobros.length > 0 && (
                      <div className="form-group ventas-no-print" style={{ marginTop: '10px' }}>
                        <label htmlFor="motivo_reversion">Motivo de la reversión</label>
                        <input
                          id="motivo_reversion"
                          type="text"
                          value={motivoReversion}
                          onChange={(e) => setMotivoReversion(e.target.value)}
                          placeholder="Ej. El cliente desistió de la compra"
                        />
                      </div>
                    )}
                  </section>
                </div>
                {cabecera && (
                  <div className="comprobante-totales">
                    <span>Cobrado: <Money valor={totalCobrado} /></span>
                    <span>Total: <Money valor={cabecera.total} /></span>
                    <span>Descuento: <Money valor={cabecera.descuento_total} /></span>
                  </div>
                )}
              </>
            )}
          </div>
        </div>
      )}
    </div>
  )
}
