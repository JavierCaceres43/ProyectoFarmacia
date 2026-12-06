import { useEffect, useMemo, useState } from 'react'
import { listarVentas } from '../services/ventasService.js'
import { EstadoBadge, Money, ResumenCard, SeccionVacia } from '../components/VentasUI.jsx'

function hoyISO() {
  return new Date().toISOString().slice(0, 10)
}

export default function DashboardVentas() {
  const [ventas, setVentas] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    const hoy = hoyISO()
    listarVentas({ desde: hoy, hasta: hoy })
      .then((datos) => { if (activo) setVentas(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message) })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [])

  const resumen = useMemo(() => {
    const confirmadas = ventas.filter((v) => v.estado === 'Confirmada')
    return {
      total: ventas.length,
      confirmadas: confirmadas.length,
      monto: confirmadas.reduce((s, v) => s + Number(v.total || 0), 0),
      ticket: confirmadas.length ? confirmadas.reduce((s, v) => s + Number(v.total || 0), 0) / confirmadas.length : 0,
    }
  }, [ventas])

  const porHora = useMemo(() => {
    const horas = Array.from({ length: 24 }, (_, i) => ({ hora: i, total: 0, cantidad: 0 }))
    ventas.forEach((v) => {
      const h = new Date(v.fecha).getHours()
      horas[h].total += Number(v.total || 0)
      horas[h].cantidad += 1
    })
    const max = Math.max(1, ...horas.map((h) => h.total))
    return horas.filter((h) => h.cantidad > 0).map((h) => ({ ...h, porcentaje: (h.total / max) * 100 }))
  }, [ventas])

  const porEstado = useMemo(() => {
    const conteo = {}
    ventas.forEach((v) => { conteo[v.estado] = (conteo[v.estado] || 0) + 1 })
    return Object.entries(conteo).map(([estado, cantidad]) => ({ estado, cantidad }))
  }, [ventas])

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Dashboard del día</h1>
          <p className="module-subtitle">Resumen de las ventas registradas hoy ({hoyISO()}).</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {cargando ? <div className="loading-state">Cargando dashboard...</div> : (
        <>
          <div className="ventas-resumen">
            <ResumenCard titulo="Ventas del día" valor={resumen.total} detalle="Registradas hoy" />
            <ResumenCard titulo="Confirmadas" valor={resumen.confirmadas} detalle="Cerradas" tono="ok" />
            <ResumenCard titulo="Monto confirmado" valor={<Money valor={resumen.monto} />} detalle="Total del día" tono="neutro" />
            <ResumenCard titulo="Ticket promedio" valor={<Money valor={resumen.ticket} />} detalle="Por venta confirmada" tono="aviso" />
          </div>

          {ventas.length === 0 ? <SeccionVacia titulo="Sin ventas hoy" mensaje="Aún no se registraron ventas en la fecha." /> : (
            <div className="ventas-dashboard-grid">
              <div className="card form-card">
                <h2>Ventas por hora</h2>
                <div className="ventas-chart">
                  {porHora.map((h) => (
                    <div key={h.hora} className="ventas-chart-row">
                      <span>{String(h.hora).padStart(2, '0')}:00</span>
                      <div className="ventas-chart-track">
                        <div className="ventas-chart-bar" style={{ width: `${h.porcentaje}%` }} />
                      </div>
                      <span><Money valor={h.total} /></span>
                    </div>
                  ))}
                </div>
              </div>
              <div className="card form-card">
                <h2>Por estado</h2>
                <table className="data-table">
                  <thead><tr><th>Estado</th><th>Cantidad</th></tr></thead>
                  <tbody>
                    {porEstado.map((e) => (
                      <tr key={e.estado}>
                        <td><EstadoBadge estado={e.estado} /></td>
                        <td>{e.cantidad}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
                <h2 style={{ marginTop: '20px' }}>Últimas ventas</h2>
                <table className="data-table">
                  <thead><tr><th>#</th><th>Cliente</th><th>Total</th><th>Estado</th></tr></thead>
                  <tbody>
                    {ventas.slice(0, 10).map((v) => (
                      <tr key={v.id_venta}>
                        <td>{v.id_venta}</td>
                        <td>{v.cliente || '—'}</td>
                        <td><Money valor={v.total} /></td>
                        <td><EstadoBadge estado={v.estado} /></td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </>
      )}
    </div>
  )
}
