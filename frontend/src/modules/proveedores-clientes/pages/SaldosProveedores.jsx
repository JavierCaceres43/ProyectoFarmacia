import { useEffect, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { listarProveedores, consultarSaldoProveedor } from '../services/proveedoresClientesService.js'
import '../proveedores-clientes.css'

const formatoMoneda = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

export default function SaldosProveedores() {
  const { tienePermiso } = useAuth()
  const puedeConsultar = tienePermiso('PROVEEDORES_GESTIONAR') || tienePermiso('COMPRAS_CONSULTAR')

  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    listarProveedores({ incluirDeshabilitados: 1 })
      .then(async (data) => {
        if (!activo) return
        const proveedores = Array.isArray(data?.items) ? data.items : []
        const enriquecidos = await Promise.all(
          proveedores.map(async (p) => {
            try {
              const saldo = await consultarSaldoProveedor(p.id_proveedor)
              return { ...p, saldoDetalle: saldo }
            } catch {
              return { ...p, saldoDetalle: null }
            }
          }),
        )
        if (activo) setItems(enriquecidos)
      })
      .catch((err) => {
        if (!activo) return
        setError(err?.message || 'No se pudieron cargar los saldos de proveedores.')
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
        <div className="loading-state" role="status">Cargando saldos de proveedores...</div>
      </div>
    )
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Proveedores y clientes</p>
          <h1>Saldos de proveedores</h1>
          <p className="module-subtitle">Consulta el saldo por pagar de cada proveedor.</p>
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
        <div className="empty-state">No hay proveedores con saldos registrados</div>
      )}

      {items.length > 0 && (
        <div className="card table-card">
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Saldos de proveedores</caption>
              <thead>
                <tr>
                  <th scope="col">Proveedor</th>
                  <th scope="col">NIT</th>
                  <th scope="col" className="pc-num">Saldo por pagar</th>
                  <th scope="col" className="pc-num">Compras pendientes</th>
                  <th scope="col">Estado</th>
                </tr>
              </thead>
              <tbody>
                {items.map((p) => {
                  const saldoDetalle = p.saldoDetalle || {}
                  const saldo = Number(saldoDetalle.saldo_por_pagar || p.saldo_por_pagar || 0)
                  const compras = Number(saldoDetalle.compras || 0)
                  const habilitado = p.estado === 'Habilitado'
                  return (
                    <tr key={p.id_proveedor}>
                      <td>{p.nombre}</td>
                      <td>{p.nit}</td>
                      <td className={`pc-num ${saldo > 0 ? 'pc-saldo-alto' : ''}`}>
                        {formatoMoneda.format(saldo)}
                      </td>
                      <td className="pc-num">{compras}</td>
                      <td>
                        <span className={`badge ${habilitado ? 'badge-success' : 'badge-danger'}`}>
                          {p.estado || 'Sin estado'}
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
