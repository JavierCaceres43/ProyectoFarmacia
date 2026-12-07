import { useEffect, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { listarTodosClientes, consultarSaldoCliente } from '../services/proveedoresClientesService.js'
import '../proveedores-clientes.css'

const formatoMoneda = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

export default function SaldosClientes() {
  const { tienePermiso } = useAuth()
  const puedeConsultar = tienePermiso('CLIENTES_GESTIONAR') || tienePermiso('VENTAS_REGISTRAR')

  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    listarTodosClientes({ incluirDeshabilitados: true })
      .then(async (data) => {
        if (!activo) return
        const clientes = Array.isArray(data) ? data : []
        const enriquecidos = await Promise.all(
          clientes.map(async (c) => {
            try {
              const saldo = await consultarSaldoCliente(c.id_cliente)
              return { ...c, saldoDetalle: saldo }
            } catch {
              return { ...c, saldoDetalle: null }
            }
          }),
        )
        if (activo) setItems(enriquecidos)
      })
      .catch((err) => {
        if (!activo) return
        setError(err?.message || 'No se pudieron cargar los saldos de clientes.')
      })
      .finally(() => {
        if (!activo) return
        setCargando(false)
      })
    return () => {
      activo = false
    }
  }, [])

  if (cargando) {
    return (
      <div className="module-page">
        <div className="loading-state" role="status">Cargando saldos de clientes...</div>
      </div>
    )
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Proveedores y clientes</p>
          <h1>Saldos de clientes</h1>
          <p className="module-subtitle">Consulta el saldo adeudado y crédito disponible de cada cliente.</p>
        </div>
      </div>

      {!puedeConsultar && (
        <div className="alert alert-warning" role="alert" aria-live="polite">
          Solo lectura
        </div>
      )}

      {error && (
        <div className="alert alert-error" role="alert">
          <p>{error}</p>
        </div>
      )}

      {items.length === 0 && (
        <div className="empty-state">No hay clientes con saldos registrados</div>
      )}

      {items.length > 0 && (
        <div className="card table-card">
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Saldos de clientes</caption>
              <thead>
                <tr>
                  <th scope="col">Cliente</th>
                  <th scope="col">Documento</th>
                  <th scope="col" className="pc-num">Límite de crédito</th>
                  <th scope="col" className="pc-num">Saldo adeudado</th>
                  <th scope="col" className="pc-num">Crédito disponible</th>
                  <th scope="col">Estado</th>
                </tr>
              </thead>
              <tbody>
                {items.map((c) => {
                  const saldoDetalle = c.saldoDetalle || {}
                  const limite = Number(c.limite_credito || 0)
                  const adeudado = Number(saldoDetalle.saldo_adeudado || 0)
                  const disponible = Number(saldoDetalle.credito_disponible || limite - adeudado)
                  const habilitado = c.estado === 'Habilitado'
                  return (
                    <tr key={c.id_cliente}>
                      <td>{c.nombre}</td>
                      <td>{c.documento || '—'}</td>
                      <td className="pc-num">{formatoMoneda.format(limite)}</td>
                      <td className={`pc-num ${adeudado > 0 ? 'pc-saldo-alto' : ''}`}>
                        {formatoMoneda.format(adeudado)}
                      </td>
                      <td className="pc-num">{formatoMoneda.format(disponible)}</td>
                      <td>
                        <span className={`badge ${habilitado ? 'badge-success' : 'badge-danger'}`}>
                          {c.estado || 'Sin estado'}
                        </span>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}
