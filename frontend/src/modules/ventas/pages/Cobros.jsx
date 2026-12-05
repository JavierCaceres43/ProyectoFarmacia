import { useEffect, useState } from 'react'
import { useLocation } from 'react-router-dom'
import {
  listarMediosPago,
  listarVentas,
  obtenerComprobante,
  obtenerSesionActual,
  registrarCobro,
} from '../services/ventasService.js'

export default function Cobros() {
  const location = useLocation()
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [ventas, setVentas] = useState([])
  const [medios, setMedios] = useState([])
  const [sesion, setSesion] = useState(null)
  const [idVenta, setIdVenta] = useState(location.state?.id_venta ? String(location.state.id_venta) : '')
  const [pendiente, setPendiente] = useState(null)
  const [idMedio, setIdMedio] = useState('')
  const [monto, setMonto] = useState('')
  const [referencia, setReferencia] = useState('')

  useEffect(() => {
    let activo = true
    Promise.all([
      listarVentas({ estado: 'Pendiente' }),
      listarMediosPago(),
      obtenerSesionActual(),
    ])
      .then(([v, m, s]) => {
        if (!activo) return
        setVentas(Array.isArray(v) ? v : [])
        setMedios(Array.isArray(m) ? m : [])
        setSesion(s)
      })
      .catch((err) => { if (activo) setError(err.message) })
    return () => { activo = false }
  }, [])

  useEffect(() => {
    if (!idVenta) { setPendiente(null); return }
    let activo = true
    obtenerComprobante(idVenta)
      .then((datos) => {
        if (!activo) return
        const total = Number(datos?.cabecera?.total || 0)
        const cobrado = (datos?.cobros || []).reduce((suma, cobro) => suma + Number(cobro.monto || 0), 0)
        setPendiente(Math.max(0, Math.round((total - cobrado) * 100) / 100))
      })
      .catch((err) => { if (activo) setError(err.message) })
    return () => { activo = false }
  }, [idVenta])

  const medio = medios.find((m) => m.id_medio === Number(idMedio))

  const guardar = async (e) => {
    e.preventDefault()
    setGuardando(true)
    setError('')
    setExito('')
    try {
      const resultado = await registrarCobro({
        id_venta: Number(idVenta),
        id_medio: Number(idMedio),
        monto: Number(monto),
        referencia: referencia || null,
      })
      setExito(`Cobro #${resultado?.id_cobro ?? ''} registrado. Pendiente: Bs ${resultado?.pendiente ?? '—'}`)
      setMonto('')
      setReferencia('')
      const datos = await obtenerComprobante(idVenta)
      const total = Number(datos?.cabecera?.total || 0)
      const cobrado = (datos?.cobros || []).reduce((suma, c) => suma + Number(c.monto || 0), 0)
      setPendiente(Math.max(0, Math.round((total - cobrado) * 100) / 100))
    } catch (err) {
      setError(err.message || 'No se pudo registrar el cobro.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Cobros</h1>
          <p className="module-subtitle">Registre cobros de una venta pendiente.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      <div className="card form-card">
        <form onSubmit={guardar}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="id_venta">Venta pendiente</label>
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
              <label>Caja activa</label>
              <input value={sesion ? `${sesion.caja || 'Caja'} #${sesion.id_sesion}` : 'Sin sesión abierta'} disabled readOnly />
            </div>
            <div className="form-group">
              <label htmlFor="id_medio">Medio de pago</label>
              <select id="id_medio" value={idMedio} onChange={(e) => setIdMedio(e.target.value)} required>
                <option value="">Seleccione...</option>
                {medios.map((m) => (
                  <option key={m.id_medio} value={m.id_medio}>
                    {m.nombre} ({m.tipo}){m.exige_referencia ? ' · requiere referencia' : ''}
                  </option>
                ))}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="monto">Monto (Bs)</label>
              <input
                id="monto"
                type="number"
                step="0.01"
                min="0.01"
                value={monto}
                onChange={(e) => setMonto(e.target.value)}
                required
              />
            </div>
            <div className="form-group">
              <label htmlFor="referencia">Referencia</label>
              <input
                id="referencia"
                type="text"
                value={referencia}
                onChange={(e) => setReferencia(e.target.value)}
                required={Boolean(medio?.exige_referencia)}
                maxLength={60}
              />
            </div>
            {pendiente !== null && (
              <div className="form-group form-group-full">
                <span className="module-subtitle">Saldo pendiente de la venta: Bs {pendiente}</span>
              </div>
            )}
          </div>
          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando || !idVenta || !idMedio}>
              {guardando ? 'Registrando...' : 'Registrar cobro'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
