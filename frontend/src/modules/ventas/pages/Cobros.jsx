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
              <label htmlFor="id_venta">ID Venta</label>
              <input id="id_venta" name="id_venta" type="number" value={form.id_venta} onChange={cambiarCampo} required />
            </div>
            <div className="form-group">
              <label htmlFor="id_medio">ID Medio de pago</label>
              <input id="id_medio" name="id_medio" type="number" value={form.id_medio} onChange={cambiarCampo} required />
            </div>
            <div className="form-group">
              <label htmlFor="monto">Monto</label>
              <input id="monto" name="monto" type="number" step="0.01" value={form.monto} onChange={cambiarCampo} required />
            </div>
            <div className="form-group">
              <label htmlFor="referencia">Referencia</label>
              <input id="referencia" name="referencia" type="text" value={form.referencia} onChange={cambiarCampo} />
            </div>
          </div>
          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Registrando...' : 'Registrar cobro'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
