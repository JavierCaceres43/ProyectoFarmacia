import { useState } from 'react'
import ReporteTabla from '../components/ReporteTabla.jsx'
import ExportarReporte from '../components/ExportarReporte.jsx'
import ReportMetadata from '../components/ReportMetadata.jsx'
import { useMetadataReporte } from '../useMetadataReporte.js'
import { ventasCliente } from '../services/reportesService.js'
import { filtrarFilas, rangoMesActual } from '../filtros.js'

const CAMPOS_MONEDA = ['total', 'descuentos', 'contado', 'credito', 'ticket_promedio']
const ETIQUETAS = {
  cliente: 'Cliente',
  documento: 'Documento',
  ventas: 'Ventas',
  total: 'Total',
  descuentos: 'Descuentos',
  contado: 'Contado',
  credito: 'Crédito',
  ticket_promedio: 'Ticket promedio',
  ultima_venta: 'Última venta',
}

export default function VentasCliente() {
  const [reporte, setReporte] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState(rangoMesActual)
  const [texto, setTexto] = useState('')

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
      const datos = await ventasCliente(filtros)
      setReporte(Array.isArray(datos) ? datos : [])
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

  const reporteFiltrado = filtrarFilas(reporte, texto)

  const metadata = useMetadataReporte({
    desde: filtros.desde,
    hasta: filtros.hasta,
    filtros: [{ etiqueta: 'Búsqueda', valor: texto }],
  })

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Ventas por cliente</h1>
          <p className="module-subtitle">Ventas confirmadas, contado, crédito y ticket promedio.</p>
        </div>
      </div>

      <ReportMetadata metadata={metadata} />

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
          <div className="form-group">
            <label htmlFor="filtro-cliente">Filtrar cliente/documento</label>
            <input id="filtro-cliente" type="search" value={texto} onChange={(e) => setTexto(e.target.value)} />
          </div>
          <button type="button" className="btn" onClick={() => setTexto('')} disabled={!texto}>
            Limpiar
          </button>
          <ExportarReporte
            nombre="reporte-ventas-cliente"
            metadata={metadata}
            secciones={[{ titulo: 'Ventas por cliente', filas: reporteFiltrado, etiquetas: ETIQUETAS, moneda: CAMPOS_MONEDA }]}
          />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando reporte...</div>
      ) : (
        <>
          <p className="module-subtitle">{reporteFiltrado.length} de {reporte.length} filas</p>
          <ReporteTabla titulo="Ventas por cliente" filas={reporteFiltrado} etiquetas={ETIQUETAS} moneda={CAMPOS_MONEDA} metadata={metadata} />
        </>
      )}
    </div>
  )
}
