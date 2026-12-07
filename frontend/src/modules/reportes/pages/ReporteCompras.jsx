import { useState } from 'react'
import { reporteCompras } from '../services/reportesService.js'
import ReporteTabla from '../components/ReporteTabla.jsx'

export default function ReporteCompras() {
  const [reporte, setReporte] = useState({})
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState({ desde: '', hasta: '' })

  const buscar = async () => {
    if (!filtros.desde || !filtros.hasta) {
      setError('Las fechas de inicio y fin son obligatorias.')
      return
    }
    if (filtros.desde > filtros.hasta) {
      setError('La fecha inicial no puede ser posterior a la fecha final.')
      return
    }
    setCargando(true)
    setError('')
    try {
      const datos = await reporteCompras(filtros)
      setReporte(datos ?? {})
    } catch (err) {
      setError(err.message || 'No se pudo generar el reporte.')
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
          <p className="module-kicker">Reportes operativos</p>
          <h1>Reporte de compras</h1>
          <p className="module-subtitle">Consulte el reporte de compras.</p>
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
            <input id="hasta" name="hasta" type="date" value={filtros.hasta} min={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <button type="button" className="btn btn-primary" onClick={buscar} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando reporte...</div>
      ) : (
        <>
          <ReporteTabla
            titulo="Compras por proveedor"
            filas={reporte.porProveedor ?? []}
            etiquetas={{
              proveedor: 'Proveedor',
              compras: 'Compras',
              total_comprado: 'Total comprado',
              saldo_por_pagar: 'Saldo por pagar',
            }}
            moneda={['total_comprado', 'saldo_por_pagar']}
          />
          <ReporteTabla
            titulo="Productos comprados"
            filas={reporte.porProducto ?? []}
            etiquetas={{
              producto: 'Producto',
              unidades: 'Unidades',
              costo_factura: 'Costo en factura',
              costo_ajustado: 'Costo ajustado',
            }}
            moneda={['costo_factura', 'costo_ajustado']}
          />
        </>
      )}
    </div>
  )
}