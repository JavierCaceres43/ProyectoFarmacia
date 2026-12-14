import { useState } from 'react'
import { reporteCompras } from '../services/reportesService.js'
import ReporteTabla from '../components/ReporteTabla.jsx'
import ExportarReporte from '../components/ExportarReporte.jsx'
import ReportMetadata from '../components/ReportMetadata.jsx'
import { useMetadataReporte } from '../useMetadataReporte.js'
import { filtrarFilas, rangoMesActual } from '../filtros.js'

export default function ReporteCompras() {
  const [reporte, setReporte] = useState({})
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const [filtros, setFiltros] = useState(() => ({
    ...rangoMesActual(),
    fecha_base: 'Factura',
    estado: '',
  }))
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

  const porProveedor = reporte.porProveedor ?? []
  const porProducto = reporte.porProducto ?? []
  const porProveedorFiltrado = filtrarFilas(porProveedor, texto)
  const porProductoFiltrado = filtrarFilas(porProducto, texto)

  const metadata = useMetadataReporte({
    desde: filtros.desde,
    hasta: filtros.hasta,
    filtros: [
      { etiqueta: 'Fecha base', valor: filtros.fecha_base },
      { etiqueta: 'Estado', valor: filtros.estado },
      { etiqueta: 'Búsqueda', valor: texto },
    ],
  })

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Reporte de compras</h1>
          <p className="module-subtitle">Consulte el reporte de compras.</p>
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
          <div className="form-group">
            <label htmlFor="fecha_base">Fecha base</label>
            <select id="fecha_base" name="fecha_base" value={filtros.fecha_base} onChange={cambiarFiltro}>
              <option value="Factura">Factura</option>
              <option value="Recepcion">Recepción</option>
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="estado">Estado</label>
            <select id="estado" name="estado" value={filtros.estado} onChange={cambiarFiltro}>
              <option value="">Todos</option>
              <option value="Registrada">Registrada</option>
              <option value="Recibida parcial">Recibida parcial</option>
              <option value="Recibida">Recibida</option>
              <option value="Anulada">Anulada</option>
            </select>
          </div>
          <button type="button" className="btn btn-primary" onClick={buscar} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
          <div className="form-group">
            <label htmlFor="filtro-proveedor-producto">Filtrar proveedor/producto</label>
            <input
              id="filtro-proveedor-producto"
              type="search"
              value={texto}
              onChange={(e) => setTexto(e.target.value)}
            />
          </div>
          <button type="button" className="btn" onClick={() => setTexto('')} disabled={!texto}>
            Limpiar
          </button>
          <ExportarReporte
            nombre="reporte-compras"
            metadata={metadata}
            secciones={[
              {
                titulo: 'Compras por proveedor',
                filas: porProveedorFiltrado,
                etiquetas: {
                  proveedor: 'Proveedor',
                  compras: 'Compras',
                  total_comprado: 'Total comprado',
                  saldo_por_pagar: 'Saldo por pagar',
                  devoluciones: 'Devoluciones',
                  unidades_devueltas: 'Unidades devueltas',
                  dev_reembolso: 'Dev. reembolso',
                  dev_nota_credito: 'Dev. nota crédito',
                  dev_reposicion: 'Dev. reposición',
                  valor_reembolso: 'Valor reembolso',
                  total_neto: 'Total neto',
                },
                moneda: ['total_comprado', 'saldo_por_pagar', 'valor_reembolso', 'total_neto'],
              },
              {
                titulo: 'Productos comprados',
                filas: porProductoFiltrado,
                etiquetas: {
                  producto: 'Producto',
                  marca: 'Marca',
                  presentacion: 'Presentación',
                  unidades: 'Unidades',
                  costo_factura: 'Costo en factura',
                  costo_ajustado: 'Costo ajustado',
                  devueltas: 'Devueltas',
                },
                moneda: ['costo_factura', 'costo_ajustado'],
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
          <p className="module-subtitle">{porProveedorFiltrado.length} de {porProveedor.length} filas</p>
          <ReporteTabla
            titulo="Compras por proveedor"
            filas={porProveedorFiltrado}
            etiquetas={{
              proveedor: 'Proveedor',
              compras: 'Compras',
              total_comprado: 'Total comprado',
              saldo_por_pagar: 'Saldo por pagar',
              devoluciones: 'Devoluciones',
              unidades_devueltas: 'Unidades devueltas',
              dev_reembolso: 'Dev. reembolso',
              dev_nota_credito: 'Dev. nota crédito',
              dev_reposicion: 'Dev. reposición',
              valor_reembolso: 'Valor reembolso',
              total_neto: 'Total neto',
            }}
            moneda={['total_comprado', 'saldo_por_pagar', 'valor_reembolso', 'total_neto']}
            metadata={metadata}
          />
          <p className="module-subtitle">{porProductoFiltrado.length} de {porProducto.length} filas</p>
          <ReporteTabla
            titulo="Productos comprados"
            filas={porProductoFiltrado}
            etiquetas={{
              producto: 'Producto',
              marca: 'Marca',
              presentacion: 'Presentación',
              unidades: 'Unidades',
              costo_factura: 'Costo en factura',
              costo_ajustado: 'Costo ajustado',
              devueltas: 'Devueltas',
            }}
            moneda={['costo_factura', 'costo_ajustado']}
            metadata={metadata}
          />
        </>
      )}
    </div>
  )
}