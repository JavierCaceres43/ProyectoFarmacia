import { useState } from 'react'
import { reporteDescuentos } from '../services/promocionesService.js'

const fmtBs = (valor) => new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
}).format(Number(valor || 0))

const fmtNum = (valor) => (valor === null || valor === undefined ? '—' : String(valor))

const fmtPct = (valor) => {
  if (valor === null || valor === undefined) return '—'
  const n = Number(valor)
  if (!Number.isFinite(n)) return '—'
  const conSigno = n > 0 ? `+${n.toFixed(2)}` : n.toFixed(2)
  return `${conSigno}%`
}

const COLUMNAS = [
  { key: 'promocion', label: 'Promoción', render: (f) => f.promocion ?? '—' },
  {
    key: 'producto',
    label: 'Producto',
    render: (f) => f.producto ?? '—',
  },
  { key: 'marca', label: 'Marca', render: (f) => fmtNum(f.marca) },
  { key: 'presentacion', label: 'Presentación', render: (f) => fmtNum(f.presentacion) },
  { key: 'unidades', label: 'Unidades', render: (f) => fmtNum(f.unidades) },
  { key: 'descuento_promocion', label: 'Desc. promoción', render: (f) => fmtBs(f.descuento_promocion) },
  { key: 'descuento_manual', label: 'Desc. manual', render: (f) => fmtBs(f.descuento_manual) },
  { key: 'descuento_total', label: 'Total desc.', render: (f) => fmtBs(f.descuento_total) },
  { key: 'ventas_netas', label: 'Ventas netas', render: (f) => fmtBs(f.ventas_netas) },
  {
    key: 'unidades_anterior',
    label: 'Unidades periodo anterior',
    numerico: true,
    render: (f) => fmtNum(f.unidades_anterior),
  },
  {
    key: 'ventas_netas_anterior',
    label: 'Ventas netas periodo anterior',
    numerico: true,
    render: (f) => (f.ventas_netas_anterior === null || f.ventas_netas_anterior === undefined ? '—' : fmtBs(f.ventas_netas_anterior)),
  },
  { key: 'variacion_unidades_pct', label: 'Var. unidades', render: (f) => fmtPct(f.variacion_unidades_pct) },
  { key: 'variacion_ventas_pct', label: 'Var. ventas', render: (f) => fmtPct(f.variacion_ventas_pct) },
]

export default function ReporteDescuentos() {
  const [reporte, setReporte] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState({ desde: '', hasta: '', id_promocion: '' })

  const buscar = async () => {
    if (!filtros.desde || !filtros.hasta) {
      setError('Las fechas de inicio y fin son obligatorias.')
      return
    }
    if (filtros.hasta < filtros.desde) {
      setError('La fecha de fin no puede ser anterior a la de inicio.')
      return
    }
    setCargando(true)
    setError('')
    try {
      const datos = await reporteDescuentos(filtros)
      setReporte(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudo generar el reporte.')
      setReporte([])
    } finally {
      setCargando(false)
    }
  }

  const cambiarFiltro = (e) => {
    const { name, value } = e.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Promociones y descuentos</p>
          <h1>Reporte de descuentos</h1>
          <p className="module-subtitle">
            Consulte el reporte de descuentos aplicados, agrupado por promoción y producto,
            con comparación contra el periodo anterior de igual duración.
          </p>
        </div>
      </div>

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="desde">Desde</label>
            <input id="desde" name="desde" type="date" value={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="hasta">Hasta</label>
            <input id="hasta" name="hasta" type="date" value={filtros.hasta} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="id_promocion">ID Promoción</label>
            <input id="id_promocion" name="id_promocion" type="number" value={filtros.id_promocion} onChange={cambiarFiltro} />
          </div>
          <button type="button" className="btn btn-primary" onClick={buscar} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando reporte...</div>
      ) : reporte.length === 0 ? (
        <div className="empty-state">No hay datos para el reporte.</div>
      ) : (
        <div className="card table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  {COLUMNAS.map((col) => (
                    <th key={col.key} scope="col">{col.label}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {reporte.map((fila) => (
                  <tr key={`${fila.id_promocion ?? 'm'}-${fila.id_producto}`}>
                    {COLUMNAS.map((col) => (
                      <td key={col.key}>{col.render(fila)}</td>
                    ))}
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
