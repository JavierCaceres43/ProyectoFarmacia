import { useState } from 'react'
import ReporteTabla from '../components/ReporteTabla.jsx'
import ExportarReporte from '../components/ExportarReporte.jsx'
import ReportMetadata from '../components/ReportMetadata.jsx'
import { useMetadataReporte } from '../useMetadataReporte.js'
import { formatearFechaReporte } from '../metadata.js'
import { antiguedadCobrar } from '../services/reportesService.js'
import { isoLocal } from '../filtros.js'

const CAMPOS_MONEDA = [
  'corriente',
  'd1_30',
  'd31_60',
  'd61_90',
  'd91_mas',
  'vencido',
  'total',
]
const CAMPOS_SUMA = ['documentos', ...CAMPOS_MONEDA]

function calcularTotales(filas) {
  const total = { cliente: 'TOTAL' }
  for (const campo of CAMPOS_SUMA) {
    total[campo] = filas.reduce((suma, fila) => suma + (Number(fila[campo]) || 0), 0)
  }
  return total
}

const ETIQUETAS = {
  id_cliente: 'ID cliente',
  cliente: 'Cliente',
  documentos: 'Documentos',
  corriente: 'Corriente',
  d1_30: '1–30 días',
  d31_60: '31–60 días',
  d61_90: '61–90 días',
  d91_mas: '91+ días',
  vencido: 'Vencido',
  total: 'Total',
  vencimiento_mas_antiguo: 'Vencimiento más antiguo',
}

export default function AntiguedadCobrar() {
  const [fechaCorte, setFechaCorte] = useState(isoLocal)
  const [reporte, setReporte] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')

  const buscar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await antiguedadCobrar({ fecha_corte: fechaCorte || null })
      setReporte(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudo generar el reporte.')
    } finally {
      setCargando(false)
    }
  }

  const totales = calcularTotales(reporte)

  const metadata = useMetadataReporte({
    rango: fechaCorte ? `Corte al ${formatearFechaReporte(fechaCorte)}` : 'Sin fecha de corte',
  })

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Antigüedad por cobrar</h1>
          <p className="module-subtitle">Saldos pendientes por cliente y vencimiento.</p>
        </div>
      </div>

      <ReportMetadata metadata={metadata} />

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="fecha_corte">Fecha de corte</label>
            <input
              id="fecha_corte"
              type="date"
              value={fechaCorte}
              onChange={(e) => setFechaCorte(e.target.value)}
            />
          </div>
          <button type="button" className="btn btn-primary" onClick={buscar} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
          <ExportarReporte
            nombre="reporte-antiguedad-cobrar"
            metadata={metadata}
            secciones={[
              { titulo: 'Antigüedad por cliente', filas: reporte, etiquetas: ETIQUETAS, moneda: CAMPOS_MONEDA },
              ...(reporte.length > 0
                ? [{ titulo: 'Total general', filas: [totales], etiquetas: ETIQUETAS, moneda: CAMPOS_MONEDA }]
                : []),
            ]}
          />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando reporte...</div>
      ) : (
        <>
          <ReporteTabla
            titulo="Antigüedad por cliente"
            filas={reporte}
            etiquetas={ETIQUETAS}
            moneda={CAMPOS_MONEDA}
            metadata={metadata}
          />
          {reporte.length > 0 && (
            <ReporteTabla
              titulo="Total general"
              filas={[totales]}
              etiquetas={ETIQUETAS}
              moneda={CAMPOS_MONEDA}
              metadata={metadata}
            />
          )}
        </>
      )}
    </div>
  )
}
