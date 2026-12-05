import { useEffect, useMemo, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { anularVenta, listarVentas } from '../services/ventasService.js'
import { ConfirmDialog, Money, ResumenCard, SeccionVacia } from '../components/VentasUI.jsx'

export default function Anulaciones() {
  const navigate = useNavigate()
  const location = useLocation()
  const { usuario } = useAuth()
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [ventas, setVentas] = useState([])
  const [idVenta, setIdVenta] = useState(location.state?.id_venta ? String(location.state.id_venta) : '')
  const [motivo, setMotivo] = useState('')
  const [confirmando, setConfirmando] = useState(false)

  useEffect(() => {
    let activo = true
    listarVentas({ estado: 'Confirmada' })
      .then((datos) => { if (activo) setVentas(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message) })
    return () => { activo = false }
  }, [])

  const venta = useMemo(() => ventas.find((v) => String(v.id_venta) === idVenta), [ventas, idVenta])

  const anular = async () => {
    setConfirmando(false)
    setGuardando(true)
    setError('')
    setExito('')
    try {
      await anularVenta(idVenta, { motivo, id_autoriza: usuario?.id_usuario })
      setExito(`Venta ${idVenta} anulada correctamente. El stock fue devuelto.`)
      setIdVenta('')
      setMotivo('')
    } catch (err) {
      setError(err.message || 'No se pudo anular la venta.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Anulaciones</h1>
          <p className="module-subtitle">Anule una venta confirmada con autorización y motivo.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      <div className="ventas-resumen">
        <ResumenCard titulo="Ventas confirmadas" valor={ventas.length} detalle="Disponibles para anular" tono="ok" />
        <ResumenCard titulo="Autoriza" valor={usuario?.nombre || '—'} detalle="Según su sesión" tono="neutro" />
        <ResumenCard titulo="Efecto" valor="Reversa total" detalle="Stock y asiento contable" tono="peligro" />
      </div>

      <div className="card form-card">
        <div className="form-grid">
          <div className="form-group">
            <label htmlFor="id_venta">Venta confirmada</label>
            <select id="id_venta" value={idVenta} onChange={(e) => setIdVenta(e.target.value)} required>
              <option value="">Seleccione...</option>
              {ventas.map((v) => (
                <option key={v.id_venta} value={v.id_venta}>
                  #{v.id_venta} · {v.cliente || 'Sin cliente'} · {v.total}
                </option>
              ))}
            </select>
          </div>
          <div className="form-group form-group-full">
            <label htmlFor="motivo">Motivo de la anulación</label>
            <textarea id="motivo" value={motivo} onChange={(e) => setMotivo(e.target.value)} required maxLength={200} rows={3} placeholder="Ej. Error de digitación en la cantidad" />
          </div>
        </div>

        {venta ? (
          <div className="ventas-actions">
            <h3>Venta #{venta.id_venta}</h3>
            <p className="module-subtitle">{venta.usuario} · {venta.cliente || 'Sin cliente'} · {venta.condicion}</p>
            <div className="ventas-totales">
              <div className="ventas-totales-fila total"><span>Total</span><Money valor={venta.total} /></div>
            </div>
            <div className="alert alert-warning" role="status" style={{ marginTop: '12px' }}>
              La anulación reversa el stock, el asiento contable y la cuenta por cobrar. Solo se permite con caja abierta y sin devoluciones posteriores.
            </div>
          </div>
        ) : (
          <SeccionVacia titulo="Sin venta seleccionada" mensaje="Elija una venta para ver el detalle antes de anular." />
        )}

        <div className="modal-actions">
          <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/ventas/listar', { state: { recargar: true } })}>
            Volver al listado
          </button>
          <button type="button" className="btn btn-danger" disabled={guardando || !idVenta || !motivo.trim()} onClick={() => setConfirmando(true)}>
            Revisar anulación
          </button>
        </div>
      </div>

      {confirmando && (
        <ConfirmDialog
          titulo="Confirmar anulación"
          mensaje={`¿Anular definitivamente la venta #${idVenta}? Motivo: ${motivo}`}
          confirmLabel="Anular venta"
          peligro
          onConfirm={anular}
          onCancel={() => setConfirmando(false)}
        />
      )}
    </div>
  )
}
