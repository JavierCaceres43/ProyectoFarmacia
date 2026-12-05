import { useEffect, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  cancelarVenta,
  confirmarVenta,
  listarVentas,
  obtenerComprobante,
} from '../services/ventasService.js'

const POR_PAGINA = 10

export default function ListarVentas() {
  const navigate = useNavigate()
  const location = useLocation()
  const { tienePermiso } = useAuth()
  const [ventas, setVentas] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [filtros, setFiltros] = useState({ desde: '', hasta: '', estado: '' })
  const [pagina, setPagina] = useState(1)
  const [comprobante, setComprobante] = useState(null)
  const [idComprobante, setIdComprobante] = useState(null)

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

  useEffect(() => {
    if (location.state?.recargar) cargar()
  }, [location.state])

  const cambiarFiltro = (e) => {
    const { name, value } = e.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  const ejecutar = async (accion, id, mensaje) => {
    setError('')
    setAviso('')
    try {
      await accion(id)
      setAviso(mensaje)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo completar la acción.')
    }
  }

  const verComprobante = async (id) => {
    setError('')
    setIdComprobante(id)
    setComprobante(null)
    try {
      setComprobante(await obtenerComprobante(id))
    } catch (err) {
      setError(err.message || 'No se pudo cargar el comprobante.')
    }
  }

  const totalPaginas = Math.max(1, Math.ceil(ventas.length / POR_PAGINA))
  const paginaActual = Math.min(pagina, totalPaginas)
  const visibles = ventas.slice((paginaActual - 1) * POR_PAGINA, paginaActual * POR_PAGINA)

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Listar ventas</h1>
          <p className="module-subtitle">Consulte el historial y gestione cada venta desde la tabla.</p>
        </div>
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
          <button type="button" className="btn btn-primary" onClick={cargar}>Buscar</button>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {aviso && <div className="alert alert-success" role="status">{aviso}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando ventas...</div>
      ) : visibles.length === 0 ? (
        <div className="empty-state">No hay ventas registradas.</div>
      ) : (
        <>
          <div className="table-card">
            <div className="table-scroll">
              <table className="data-table">
                <thead>
                  <tr>
                    <th scope="col">ID</th>
                    <th scope="col">Fecha</th>
                    <th scope="col">Vendedor</th>
                    <th scope="col">Cliente</th>
                    <th scope="col">Condición</th>
                    <th scope="col">Total</th>
                    <th scope="col">Estado</th>
                    <th scope="col">Acciones</th>
                  </tr>
                </thead>
                <tbody>
                  {visibles.map((venta) => (
                    <tr key={venta.id_venta}>
                      <td>{venta.id_venta}</td>
                      <td>{venta.fecha ? new Date(venta.fecha).toLocaleString() : '—'}</td>
                      <td>{venta.usuario || '—'}</td>
                      <td>{venta.cliente || '—'}</td>
                      <td>{venta.condicion || '—'}</td>
                      <td>{venta.total ?? '—'}</td>
                      <td>{venta.estado || '—'}</td>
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
                                onClick={() => ejecutar(
                                  (id) => confirmarVenta(id, { a_credito: false }),
                                  venta.id_venta,
                                  `Venta ${venta.id_venta} confirmada.`,
                                )}
                              >
                                Confirmar
                              </button>
                              <button
                                type="button"
                                className="btn btn-small btn-danger"
                                onClick={() => ejecutar(
                                  cancelarVenta,
                                  venta.id_venta,
                                  `Venta ${venta.id_venta} cancelada.`,
                                )}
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
            <span>Página {paginaActual} de {totalPaginas} · {ventas.length} ventas</span>
            <button type="button" className="btn btn-small" disabled={paginaActual >= totalPaginas} onClick={() => setPagina(paginaActual + 1)}>
              Siguiente
            </button>
          </div>
        </>
      )}

      {idComprobante && (
        <div className="ventas-modal" role="dialog" aria-modal="true" aria-label="Comprobante de venta">
          <div className="card">
            <div className="ventas-modal-header">
              <h2>Comprobante #{idComprobante}</h2>
              <button type="button" className="btn btn-small" onClick={() => { setComprobante(null); setIdComprobante(null) }}>
                Cerrar
              </button>
            </div>
            {!comprobante ? (
              <div className="loading-state">Cargando comprobante...</div>
            ) : (
              <div className="comprobante-grid">
                <section>
                  <h3>Cabecera</h3>
                  {comprobante.cabecera ? (
                    <table className="data-table">
                      <tbody>
                        {Object.entries(comprobante.cabecera).map(([clave, valor]) => (
                          <tr key={clave}><th scope="row">{clave}</th><td>{valor ?? '—'}</td></tr>
                        ))}
                      </tbody>
                    </table>
                  ) : <p className="empty-state">Sin cabecera.</p>}
                </section>
                <section>
                  <h3>Líneas</h3>
                  {comprobante.lineas.length === 0 ? <p className="empty-state">Sin líneas.</p> : (
                    <table className="data-table">
                      <thead><tr>{Object.keys(comprobante.lineas[0]).map((clave) => <th key={clave} scope="col">{clave}</th>)}</tr></thead>
                      <tbody>
                        {comprobante.lineas.map((linea, i) => (
                          <tr key={i}>{Object.values(linea).map((valor, j) => <td key={j}>{valor ?? '—'}</td>)}</tr>
                        ))}
                      </tbody>
                    </table>
                  )}
                </section>
                <section>
                  <h3>Cobros</h3>
                  {comprobante.cobros.length === 0 ? <p className="empty-state">Sin cobros.</p> : (
                    <table className="data-table">
                      <thead><tr>{Object.keys(comprobante.cobros[0]).map((clave) => <th key={clave} scope="col">{clave}</th>)}</tr></thead>
                      <tbody>
                        {comprobante.cobros.map((cobro, i) => (
                          <tr key={i}>{Object.values(cobro).map((valor, j) => <td key={j}>{valor ?? '—'}</td>)}</tr>
                        ))}
                      </tbody>
                    </table>
                  )}
                </section>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  )
}
