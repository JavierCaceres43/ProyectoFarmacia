import { useEffect, useState } from 'react'
import { reporteInventario } from '../services/reportesService.js'
import ReporteTabla from '../components/ReporteTabla.jsx'

export default function ReporteInventario() {
  const [reporte, setReporte] = useState({})
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [diasVencimiento, setDiasVencimiento] = useState('60')

  const buscar = async () => {
    const mensajeDias = 'Los días de vencimiento deben ser un número entero mayor o igual a 0.'
    const campoDias = document.getElementById('dias_vencimiento')
    if (campoDias?.validity?.badInput) {
      setError(mensajeDias)
      return
    }
    if (diasVencimiento.trim() !== '') {
      const dias = Number(diasVencimiento)
      if (!Number.isInteger(dias) || dias < 0) {
        setError(mensajeDias)
        return
      }
    }
    setCargando(true)
    setError('')
    try {
      const datos = await reporteInventario({ dias_vencimiento: diasVencimiento })
      setReporte(datos ?? {})
    } catch (err) {
      setError(err.message || 'No se pudo generar el reporte.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    let activo = true
    buscar().then(() => { if (!activo) return })
    return () => { activo = false }
  }, [])

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Inventario valorizado</h1>
          <p className="module-subtitle">Consulte el reporte de inventario valorizado.</p>
        </div>
      </div>

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="dias_vencimiento">Días de vencimiento</label>
            <input
              id="dias_vencimiento"
              type="number"
              value={diasVencimiento}
              min="0"
              step="1"
              onChange={(e) => setDiasVencimiento(e.target.value)}
            />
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
            titulo="Inventario valorizado"
            filas={reporte.valorizado ?? []}
            etiquetas={{
              producto: 'Producto',
              unidades: 'Unidades',
              valor_al_costo: 'Valor al costo',
            }}
            moneda={['valor_al_costo']}
          />
          <ReporteTabla
            titulo="Vencimientos"
            filas={reporte.vencimientos ?? []}
            etiquetas={{
              id_producto: 'ID producto',
              nombre: 'Producto',
              presentacion: 'Presentación',
              id_lote: 'ID lote',
              numero_lote: 'Número de lote',
              fecha_vencimiento: 'Fecha de vencimiento',
              cantidad: 'Cantidad',
              dias_restantes: 'Días restantes',
              situacion: 'Situación',
            }}
          />
        </>
      )}
    </div>
  )
}