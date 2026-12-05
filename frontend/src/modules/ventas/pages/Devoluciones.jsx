import { useEffect, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import {
  listarDetalleVenta,
  listarVentas,
  obtenerSesionActual,
  registrarDevolucion,
} from '../services/ventasService.js'

export default function Devoluciones() {
  const navigate = useNavigate()
  const location = useLocation()
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [ventas, setVentas] = useState([])
  const [lineas, setLineas] = useState([])
  const [sesion, setSesion] = useState(null)
  const [idVenta, setIdVenta] = useState(location.state?.id_venta ? String(location.state.id_venta) : '')
  const [motivo, setMotivo] = useState('')
  const [tipoEfecto, setTipoEfecto] = useState('Reembolso')

  useEffect(() => {
    let activo = true
    Promise.all([listarVentas({ estado: 'Confirmada' }), obtenerSesionActual()])
      .then(([v, s]) => {
        if (!activo) return
        setVentas(Array.isArray(v) ? v : [])
        setSesion(s)
      })
      .catch((err) => { if (activo) setError(err.message) })
    return () => { activo = false }
  }, [])

  useEffect(() => {
    if (!idVenta) { setLineas([]); return }
    let activo = true
    listarDetalleVenta(idVenta)
      .then((datos) => {
        if (!activo) return
        const filas = (Array.isArray(datos) ? datos : []).map((linea) => ({
          ...linea,
          cantidad_original: Number(linea.cantidad),
          cantidad: Math.min(Number(linea.cantidad_disponible ?? linea.cantidad ?? 0), 1) || 0,
          estado_producto: 'Reutilizable',
          incluida: true,
        }))
        setLineas(filas)
      })
      .catch((err) => { if (activo) setError(err.message) })
    return () => { activo = false }
  }, [idVenta])

  const cambiarLinea = (idDetalle, campo, valor) => {
    setLineas((actual) => actual.map((linea) => (
      linea.id_detalle === idDetalle ? { ...linea, [campo]: valor } : linea
    )))
  }

  const guardar = async (e) => {
    e.preventDefault()
    setGuardando(true)
    setError('')
    setExito('')
    try {
      const detalle = lineas
        .filter((linea) => linea.incluida && Number(linea.cantidad) > 0)
        .map((linea) => ({
          id_detalle_venta: linea.id_detalle,
          cantidad: Number(linea.cantidad),
          estado_producto: linea.estado_producto,
        }))
      const resultado = await registrarDevolucion(idVenta, {
        motivo,
        tipo_efecto: tipoEfecto,
        detalle,
        id_sesion: sesion?.id_sesion || null,
      })
      setExito(`Devolución #${resultado?.id_devolucion ?? ''} registrada. Valor Bs ${resultado?.valor_devuelto ?? '—'}`)
      setMotivo('')
      const datos = await listarDetalleVenta(idVenta)
      setLineas((Array.isArray(datos) ? datos : []).map((linea) => ({
        ...linea,
        cantidad_original: Number(linea.cantidad),
        cantidad: Math.min(Number(linea.cantidad_disponible ?? 0), 1) || 0,
        estado_producto: 'Reutilizable',
        incluida: Number(linea.cantidad_disponible) > 0,
      })))
    } catch (err) {
      setError(err.message || 'No se pudo registrar la devolución.')
    } finally {
      setGuardando(false)
    }
  }

  const hayLineas = lineas.some((linea) => linea.incluida && Number(linea.cantidad) > 0)

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Devoluciones</h1>
          <p className="module-subtitle">Devuelva productos de una venta confirmada indicando cantidades y estado.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      <div className="card form-card">
        <form onSubmit={guardar}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="id_venta">Venta confirmada</label>
              <select id="id_venta" value={idVenta} onChange={(e) => setIdVenta(e.target.value)} required>
                <option value="">Seleccione...</option>
                {ventas.map((venta) => (
                  <option key={venta.id_venta} value={venta.id_venta}>
                    #{venta.id_venta} · {venta.cliente || 'Sin cliente'} · Bs {venta.total}
                  </option>
                ))}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="tipo_efecto">Efecto</label>
              <select id="tipo_efecto" value={tipoEfecto} onChange={(e) => setTipoEfecto(e.target.value)}>
                <option value="Reembolso">Reembolso en efectivo</option>
                <option value="Cambio">Cambio</option>
                <option value="NotaCredito">Nota de crédito</option>
              </select>
            </div>
            <div className="form-group">
              <label>Caja activa {tipoEfecto === 'Reembolso' ? '(obligatoria)' : ''}</label>
              <input
                value={sesion ? `${sesion.caja || 'Caja'} #${sesion.id_sesion}` : 'Sin sesión abierta'}
                disabled
                readOnly
              />
            </div>
            <div className="form-group form-group-full">
              <label htmlFor="motivo">Motivo</label>
              <textarea
                id="motivo"
                value={motivo}
                onChange={(e) => setMotivo(e.target.value)}
                required
                maxLength={200}
                rows={3}
              />
            </div>
          </div>

          <h3 style={{ marginTop: '16px', marginBottom: '8px' }}>Productos de la venta</h3>
          {!idVenta ? (
            <p className="empty-state">Seleccione una venta para ver sus líneas.</p>
          ) : lineas.length === 0 ? (
            <p className="empty-state">La venta no tiene líneas disponibles para devolver.</p>
          ) : (
            <div className="table-card">
              <div className="table-scroll">
                <table className="data-table">
                  <thead>
                    <tr>
                      <th scope="col">Incluir</th>
                      <th scope="col">Detalle</th>
                      <th scope="col">Producto</th>
                      <th scope="col">Vendido</th>
                      <th scope="col">Disponible</th>
                      <th scope="col">Cantidad</th>
                      <th scope="col">Estado</th>
                    </tr>
                  </thead>
                  <tbody>
                    {lineas.map((linea) => (
                      <tr key={linea.id_detalle}>
                        <td>
                          <input
                            type="checkbox"
                            checked={linea.incluida}
                            disabled={Number(linea.cantidad_disponible) <= 0}
                            onChange={(e) => cambiarLinea(linea.id_detalle, 'incluida', e.target.checked)}
                          />
                        </td>
                        <td>{linea.id_detalle}</td>
                        <td>{linea.producto || '—'}</td>
                        <td>{linea.cantidad_original ?? linea.cantidad}</td>
                        <td>{linea.cantidad_disponible}</td>
                        <td>
                          <input
                            type="number"
                            min="0"
                            max={linea.cantidad_disponible}
                            step="1"
                            value={linea.cantidad}
                            disabled={!linea.incluida}
                            onChange={(e) => cambiarLinea(linea.id_detalle, 'cantidad', e.target.value)}
                          />
                        </td>
                        <td>
                          <select
                            value={linea.estado_producto}
                            disabled={!linea.incluida}
                            onChange={(e) => cambiarLinea(linea.id_detalle, 'estado_producto', e.target.value)}
                          >
                            <option value="Reutilizable">Reutilizable</option>
                            <option value="Danado">Dañado</option>
                          </select>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          <div className="modal-actions">
            <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/ventas/listar', { state: { recargar: true } })}>
              Volver al listado
            </button>
            <button type="submit" className="btn btn-primary" disabled={guardando || !idVenta || !hayLineas}>
              {guardando ? 'Registrando...' : 'Registrar devolución'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
