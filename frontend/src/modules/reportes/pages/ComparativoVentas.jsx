import { useState } from 'react'
import ReporteTabla from '../components/ReporteTabla.jsx'
import ExportarReporte from '../components/ExportarReporte.jsx'
import { comparativoVentas } from '../services/reportesService.js'
import { filtrarFilas, rangoComparable } from '../filtros.js'

const CAMPOS_MONEDA = ['importe_1', 'importe_2', 'variacion_importe']
const ETIQUETAS = {
  categoria: 'Categoría',
  importe_1: 'Importe período 1',
  unidades_1: 'Unidades período 1',
  importe_2: 'Importe período 2',
  unidades_2: 'Unidades período 2',
  variacion_importe: 'Variación importe',
  variacion_pct: 'Variación %',
}

export default function ComparativoVentas() {
  const [reporte, setReporte] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [periodo1, setPeriodo1] = useState(() => rangoComparable().periodo1)
  const [periodo2, setPeriodo2] = useState(() => rangoComparable().periodo2)
  const [texto, setTexto] = useState('')

  const buscar = async () => {
    if (!periodo1.desde || !periodo1.hasta || !periodo2.desde || !periodo2.hasta) {
      setError('Las fechas de ambos períodos son obligatorias.')
      return
    }
    if (periodo1.desde > periodo1.hasta || periodo2.desde > periodo2.hasta) {
      setError('La fecha inicial de cada período no puede ser posterior a su fecha final.')
      return
    }
    setCargando(true)
    setError('')
    try {
      const datos = await comparativoVentas({
        desde1: periodo1.desde, hasta1: periodo1.hasta,
        desde2: periodo2.desde, hasta2: periodo2.hasta,
      })
      setReporte(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudo generar el reporte.')
    } finally {
      setCargando(false)
    }
  }

  const cambiarPeriodo = (setter) => (e) => {
    const { name, value } = e.target
    setter((actual) => ({ ...actual, [name]: value }))
  }

  const reporteFiltrado = filtrarFilas(reporte, texto)

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Comparativo de ventas</h1>
          <p className="module-subtitle">Ventas por categoría entre dos períodos. Por defecto se compara el mismo tramo del mes anterior.</p>
        </div>
      </div>

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="desde1">Período 1 · desde</label>
            <input id="desde1" name="desde" type="date" value={periodo1.desde} onChange={cambiarPeriodo(setPeriodo1)} />
          </div>
          <div className="form-group">
            <label htmlFor="hasta1">Período 1 · hasta</label>
            <input id="hasta1" name="hasta" type="date" value={periodo1.hasta} min={periodo1.desde} onChange={cambiarPeriodo(setPeriodo1)} />
          </div>
          <div className="form-group">
            <label htmlFor="desde2">Período 2 · desde</label>
            <input id="desde2" name="desde" type="date" value={periodo2.desde} onChange={cambiarPeriodo(setPeriodo2)} />
          </div>
          <div className="form-group">
            <label htmlFor="hasta2">Período 2 · hasta</label>
            <input id="hasta2" name="hasta" type="date" value={periodo2.hasta} min={periodo2.desde} onChange={cambiarPeriodo(setPeriodo2)} />
          </div>
          <button type="button" className="btn btn-primary" onClick={buscar} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
          <div className="form-group">
            <label htmlFor="filtro-comparativo">Filtrar categoría</label>
            <input id="filtro-comparativo" type="search" value={texto} onChange={(e) => setTexto(e.target.value)} />
          </div>
          <button type="button" className="btn" onClick={() => setTexto('')} disabled={!texto}>
            Limpiar
          </button>
          <ExportarReporte
            nombre="reporte-comparativo-ventas"
            secciones={[{ titulo: 'Comparativo de ventas por categoría', filas: reporteFiltrado, etiquetas: ETIQUETAS, moneda: CAMPOS_MONEDA }]}
          />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando reporte...</div>
      ) : (
        <>
          <p className="module-subtitle">{reporteFiltrado.length} de {reporte.length} filas</p>
          <ReporteTabla titulo="Comparativo de ventas por categoría" filas={reporteFiltrado} etiquetas={ETIQUETAS} moneda={CAMPOS_MONEDA} />
        </>
      )}
    </div>
  )
}
