import { useEffect, useState } from 'react'
import { listarCuentasPorCobrar, registrarCobroCuenta } from '../services/ventasService.js'

export default function CuentasPorCobrar() {
  const [cuentas, setCuentas] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [soloPendientes, setSoloPendientes] = useState(true)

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
    cargar().then(() => { if (!activo) return })
    return () => { activo = false }
  }, [soloPendientes])

  const cobrar = async (cuenta) => {
    const monto = prompt(`Monto a cobrar (saldo: ${cuenta.saldo || cuenta.monto_pendiente || '—'}):`)
    if (monto === null || !monto.trim()) return
    const idMedio = prompt('ID del medio de pago:')
    if (idMedio === null || !idMedio.trim()) return
    try {
      await registrarCobroCuenta({ id_cuenta: cuenta.id_cuenta, monto: Number(monto), id_medio: Number(idMedio) })
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo registrar el cobro.')
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Cuentas por cobrar</h1>
          <p className="module-subtitle">Consulte las cuentas por cobrar de clientes.</p>
        </div>
        <label style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <input type="checkbox" checked={soloPendientes} onChange={(e) => setSoloPendientes(e.target.checked)} />
          Solo pendientes
        </label>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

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
    </div>
  )
}