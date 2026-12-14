import { useState } from 'react'
import { reporteVentas } from '../services/reportesService.js'
import ReporteTabla from '../components/ReporteTabla.jsx'
import ExportarReporte from '../components/ExportarReporte.jsx'
import ReportMetadata from '../components/ReportMetadata.jsx'
import { useMetadataReporte } from '../useMetadataReporte.js'
import { filtrarFilas, rangoMesActual } from '../filtros.js'

export default function ReporteVentas() {
  const [reporte, setReporte] = useState({})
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
      const datos = await reporteVentas(filtros)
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

  const porDia = reporte.porDia ?? []
  const porProducto = reporte.porProducto ?? []
  const porMedioPago = reporte.porMedioPago ?? []
  const porDiaFiltrado = filtrarFilas(porDia, texto)
  const porProductoFiltrado = filtrarFilas(porProducto, texto)
  const porMedioPagoFiltrado = filtrarFilas(porMedioPago, texto)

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
          <h1>Reporte de ventas</h1>
          <p className="module-subtitle">Consulte el reporte de ventas.</p>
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
            <label htmlFor="filtro-producto-medio">Filtrar producto/medio</label>
            <input
              id="filtro-producto-medio"
              type="search"
              value={texto}
              onChange={(e) => setTexto(e.target.value)}
            />
          </div>
          <button type="button" className="btn" onClick={() => setTexto('')} disabled={!texto}>
            Limpiar
          </button>
          <ExportarReporte
            nombre="reporte-ventas"
            metadata={metadata}
            secciones={[
              {
                titulo: 'Ventas por día',
                filas: porDiaFiltrado,
                etiquetas: {
                  dia: 'Día',
                  ventas: 'Ventas',
                  total: 'Total',
                  descuentos: 'Descuentos',
                  devoluciones: 'Devoluciones',
                  total_neto: 'Total neto',
                },
                moneda: ['total', 'descuentos', 'devoluciones', 'total_neto'],
              },
              {
                titulo: 'Productos vendidos',
                filas: porProductoFiltrado,
                etiquetas: {
                  producto: 'Producto',
                  marca: 'Marca',
                  presentacion: 'Presentación',
                  unidades: 'Unidades',
                  importe: 'Importe',
                  devueltas: 'Devueltas',
                  importe_neto: 'Importe neto',
                },
                moneda: ['importe', 'importe_neto'],
              },
              {
                titulo: 'Cobros por medio de pago',
                filas: porMedioPagoFiltrado,
                etiquetas: {
                  medio_pago: 'Medio de pago',
                  tipo_cobro: 'Tipo de cobro',
                  cobros: 'Cobros',
                  importe: 'Importe',
                },
                moneda: ['importe'],
              },
            ]}
          />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Generando reporte...</div>
      ) : (
        <>
          <p className="module-subtitle">{porDiaFiltrado.length} de {porDia.length} filas</p>
          <ReporteTabla
            titulo="Ventas por día"
            filas={porDiaFiltrado}
            etiquetas={{
              dia: 'Día',
              ventas: 'Ventas',
              total: 'Total',
              descuentos: 'Descuentos',
              devoluciones: 'Devoluciones',
              total_neto: 'Total neto',
            }}
            moneda={['total', 'descuentos', 'devoluciones', 'total_neto']}
            metadata={metadata}
          />
          <p className="module-subtitle">{porProductoFiltrado.length} de {porProducto.length} filas</p>
          <ReporteTabla
            titulo="Productos vendidos"
            filas={porProductoFiltrado}
            etiquetas={{
              producto: 'Producto',
              marca: 'Marca',
              presentacion: 'Presentación',
              unidades: 'Unidades',
              importe: 'Importe',
              devueltas: 'Devueltas',
              importe_neto: 'Importe neto',
            }}
            moneda={['importe', 'importe_neto']}
            metadata={metadata}
          />
          <p className="module-subtitle">{porMedioPagoFiltrado.length} de {porMedioPago.length} filas</p>
          <ReporteTabla
            titulo="Cobros por medio de pago"
            filas={porMedioPagoFiltrado}
            etiquetas={{
              medio_pago: 'Medio de pago',
              tipo_cobro: 'Tipo de cobro',
              cobros: 'Cobros',
              importe: 'Importe',
            }}
            moneda={['importe']}
            metadata={metadata}
          />
        </>
      )}
    </div>
  )
}