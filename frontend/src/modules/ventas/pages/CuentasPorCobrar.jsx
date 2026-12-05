import { useEffect, useState } from 'react'
import {
  listarCuentasPorCobrar,
  listarMediosPago,
  obtenerSesionActual,
  registrarCobroCuenta,
} from '../services/ventasService.js'

export default function CuentasPorCobrar() {
  const [cuentas, setCuentas] = useState([])
  const [medios, setMedios] = useState([])
  const [sesion, setSesion] = useState(null)
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [soloPendientes, setSoloPendientes] = useState(true)
  const [cuenta, setCuenta] = useState(null)
  const [monto, setMonto] = useState('')
  const [idMedio, setIdMedio] = useState('')
  const [referencia, setReferencia] = useState('')

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarCuentasPorCobrar({ solo_pendientes: soloPendientes })
      setCuentas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar las cuentas por cobrar.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    let activo = true
    Promise.all([listarMediosPago(), obtenerSesionActual()])
      .then(([m, s]) => {
        if (!activo) return
        setMedios(Array.isArray(m) ? m : [])
        setSesion(s)
      })
      .catch((err) => { if (activo) setError(err.message) })
    return () => { activo = false }
  }, [])

  useEffect(() => { cargar() }, [soloPendientes])

  const abrirCobro = (item) => {
    setCuenta(item)
    setMonto(String(item.saldo ?? ''))
    setIdMedio('')
    setReferencia('')
    setAviso('')
    setError('')
  }

  const cobrar = async (e) => {
    e.preventDefault()
    setError('')
    setAviso('')
    try {
      const resultado = await registrarCobroCuenta({
        id_cuenta: cuenta.id_cuenta,
        monto: Number(monto),
        id_medio: Number(idMedio),
        referencia: referencia || null,
        id_sesion: sesion?.id_sesion || null,
      })
      setAviso(`Cobro registrado. Saldo restante: Bs ${resultado?.saldo_restante ?? '—'}`)
      setCuenta(null)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo registrar el cobro.')
    }
  }

  const medio = medios.find((m) => m.id_medio === Number(idMedio))

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Cuentas por cobrar</h1>
          <p className="module-subtitle">Consulte y cobre los saldos de sus clientes.</p>
        </div>
        <label style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <input
            type="checkbox"
            checked={soloPendientes}
            onChange={(e) => setSoloPendientes(e.target.checked)}
          />
          Solo pendientes
        </label>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {aviso && <div className="alert alert-success" role="status">{aviso}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando cuentas...</div>
      ) : cuentas.length === 0 ? (
        <div className="empty-state">No hay cuentas por cobrar.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Cuenta</th>
                  <th scope="col">Cliente</th>
                  <th scope="col">Venta</th>
                  <th scope="col">Monto original</th>
                  <th scope="col">Saldo</th>
                  <th scope="col">Vencimiento</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {cuentas.map((item) => (
                  <tr key={item.id_cuenta}>
                    <td>{item.id_cuenta}</td>
                    <td>{item.cliente || '—'}</td>
                    <td>{item.id_venta}</td>
                    <td>{item.monto_original ?? '—'}</td>
                    <td>{item.saldo ?? '—'}</td>
                    <td>{item.vencimiento || '—'}</td>
                    <td>{item.estado || '—'}</td>
                    <td>
                      <button type="button" className="btn btn-small" onClick={() => abrirCobro(item)}>
                        Cobrar
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {cuenta && (
        <div className="card form-card ventas-actions">
          <h3>Cobrar cuenta #{cuenta.id_cuenta} · {cuenta.cliente}</h3>
          <form onSubmit={cobrar}>
            <div className="form-grid">
              <div className="form-group">
                <label htmlFor="monto">Monto (Bs)</label>
                <input
                  id="monto"
                  type="number"
                  step="0.01"
                  min="0.01"
                  max={cuenta.saldo}
                  value={monto}
                  onChange={(e) => setMonto(e.target.value)}
                  required
                />
              </div>
              <div className="form-group">
                <label htmlFor="id_medio">Medio de pago</label>
                <select id="id_medio" value={idMedio} onChange={(e) => setIdMedio(e.target.value)} required>
                  <option value="">Seleccione...</option>
                  {medios.map((m) => (
                    <option key={m.id_medio} value={m.id_medio}>
                      {m.nombre} ({m.tipo})
                    </option>
                  ))}
                </select>
              </div>
              <div className="form-group">
                <label>Caja activa</label>
                <input value={sesion ? `${sesion.caja || 'Caja'} #${sesion.id_sesion}` : 'Sin sesión abierta'} disabled readOnly />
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
            </div>
            <div className="modal-actions">
              <button type="button" className="btn btn-outline" onClick={() => setCuenta(null)}>Cancelar</button>
              <button type="submit" className="btn btn-primary">Registrar cobro</button>
            </div>
          </form>
        </div>
      )}
    </div>
  )
}
