import { useEffect, useMemo, useState } from 'react'
import { useLocation } from 'react-router-dom'
import {
  listarMediosPago,
  listarSaldosFavor,
  listarVentas,
  obtenerComprobante,
  obtenerSesionActual,
  registrarCobro,
} from '../services/ventasService.js'
import { BarraProgreso, Money, ResumenCard, SeccionVacia } from '../components/VentasUI.jsx'

export default function Cobros() {
  const location = useLocation()
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [ventas, setVentas] = useState([])
  const [medios, setMedios] = useState([])
  const [sesion, setSesion] = useState(null)
  const [idVenta, setIdVenta] = useState(location.state?.id_venta ? String(location.state.id_venta) : '')
  const [comprobante, setComprobante] = useState(null)
  const [idMedio, setIdMedio] = useState('')
  const [saldos, setSaldos] = useState([])
  const [idSaldo, setIdSaldo] = useState('')
  const [monto, setMonto] = useState('')
  const [referencia, setReferencia] = useState('')

  useEffect(() => {
    let activo = true
    Promise.all([listarVentas({ estado: 'Pendiente' }), listarMediosPago(), obtenerSesionActual()])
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
    if (!idVenta) { setComprobante(null); return }
    let activo = true
    obtenerComprobante(idVenta)
      .then((datos) => { if (activo) setComprobante(datos) })
      .catch((err) => { if (activo) setError(err.message) })
    return () => { activo = false }
  }, [idVenta])

  const idCliente = comprobante?.cabecera?.id_cliente

  useEffect(() => {
    if (!idCliente) { setSaldos([]); setIdSaldo(''); return }
    let activo = true
    listarSaldosFavor(idCliente)
      .then((datos) => { if (activo) setSaldos(Array.isArray(datos) ? datos : []) })
      .catch(() => { if (activo) setSaldos([]) })
    return () => { activo = false }
  }, [idCliente])

  const total = Number(comprobante?.cabecera?.total || 0)
  const cobros = comprobante?.cobros || []
  const cobrado = useMemo(() => cobros.reduce((suma, c) => suma + Number(c.monto || 0), 0), [cobros])
  const pendiente = Math.max(0, Math.round((total - cobrado) * 100) / 100)
  const medio = medios.find((m) => m.id_medio === Number(idMedio))
  const venta = ventas.find((v) => String(v.id_venta) === idVenta)

  const recargar = async () => {
    const datos = await obtenerComprobante(idVenta)
    setComprobante(datos)
  }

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
        ...(medio?.tipo === 'SaldoFavor' ? { id_saldo: Number(idSaldo) } : {}),
      })
      setExito(`Cobro #${resultado?.id_cobro ?? ''} registrado. Pendiente: ${resultado?.pendiente ?? '—'}`)
      setMonto('')
      setReferencia('')
      await recargar()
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
          <p className="module-subtitle">Registre cobros parciales o totales de ventas pendientes.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      <div className="ventas-resumen">
        <ResumenCard titulo="Total de la venta" valor={<Money valor={total} />} detalle={venta ? `Venta #${venta.id_venta}` : 'Seleccione una venta'} tono="neutro" />
        <ResumenCard titulo="Cobrado" valor={<Money valor={cobrado} />} detalle={`${cobros.length} cobro(s)`} tono="ok" />
        <ResumenCard titulo="Pendiente" valor={<Money valor={pendiente} />} detalle="Saldo por cobrar" tono="aviso" />
      </div>

      <div className="card form-card">
        <form onSubmit={guardar}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="id_venta">Venta pendiente</label>
              <select id="id_venta" value={idVenta} onChange={(e) => { setIdVenta(e.target.value); setExito('') }} required>
                <option value="">Seleccione...</option>
                {ventas.map((v) => (
                  <option key={v.id_venta} value={v.id_venta}>
                    #{v.id_venta} · {v.cliente || 'Sin cliente'} · {v.total}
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
                    {m.nombre} ({m.tipo}){m.exige_referencia ? ' · ref. obligatoria' : ''}
                  </option>
                ))}
              </select>
            </div>
            {medio?.tipo === 'SaldoFavor' && (
              <div className="form-group">
                <label htmlFor="id_saldo">Saldo a favor del cliente</label>
                <select id="id_saldo" value={idSaldo} onChange={(e) => setIdSaldo(e.target.value)} required>
                  <option value="">Seleccione...</option>
                  {saldos.map((s) => (
                    <option key={s.id_saldo} value={s.id_saldo}>
                      #{s.id_saldo} · disponible {s.saldo}
                    </option>
                  ))}
                </select>
                {saldos.length === 0 && <small>Este cliente no tiene saldo a favor vigente.</small>}
              </div>
            )}
            <div className="form-group">
              <label htmlFor="monto">Monto (Bs)</label>
              <input id="monto" type="number" step="0.01" min="0.01" max={pendiente || undefined} value={monto} onChange={(e) => setMonto(e.target.value)} required />
            </div>
            <div className="form-group">
              <label htmlFor="referencia">Referencia</label>
              <input id="referencia" type="text" value={referencia} onChange={(e) => setReferencia(e.target.value)} required={Boolean(medio?.exige_referencia)} maxLength={60} />
            </div>
          </div>

          {total > 0 && (
            <div style={{ margin: '14px 0' }}>
              <BarraProgreso valor={cobrado} maximo={total} />
            </div>
          )}

          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando || !idVenta || !idMedio || pendiente <= 0 || (medio?.tipo === 'SaldoFavor' && !idSaldo)}>
              {guardando ? 'Registrando...' : 'Registrar cobro'}
            </button>
          </div>
        </form>
      </div>

      <div className="card form-card" style={{ marginTop: '16px' }}>
        <h3>Cobros de la venta</h3>
        {!idVenta ? (
          <SeccionVacia titulo="Sin venta" mensaje="Seleccione una venta para ver sus cobros." />
        ) : cobros.length === 0 ? (
          <SeccionVacia titulo="Aún sin cobros" mensaje="Registre el primer cobro de esta venta." />
        ) : (
          <div className="table-card">
            <div className="table-scroll">
              <table className="data-table">
                <thead><tr><th>Medio</th><th>Monto</th><th>Referencia</th></tr></thead>
                <tbody>
                  {cobros.map((cobro, i) => (
                    <tr key={i}>
                      <td>{cobro.medio}</td>
                      <td className="numero"><Money valor={cobro.monto} /></td>
                      <td>{cobro.referencia || '—'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}
