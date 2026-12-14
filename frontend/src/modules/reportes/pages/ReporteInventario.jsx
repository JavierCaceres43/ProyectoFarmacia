import { useEffect, useState } from 'react'
import { reporteInventario } from '../services/reportesService.js'
import ReporteTabla from '../components/ReporteTabla.jsx'
import ExportarReporte from '../components/ExportarReporte.jsx'
import ReportMetadata from '../components/ReportMetadata.jsx'
import { useMetadataReporte } from '../useMetadataReporte.js'
import { filtrarFilas } from '../filtros.js'

const DIAS_VENCIMIENTO_INICIAL = '60'

export default function ReporteInventario() {
  const [reporte, setReporte] = useState({})
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [diasVencimiento, setDiasVencimiento] = useState(DIAS_VENCIMIENTO_INICIAL)
  const [texto, setTexto] = useState('')
  const [situacion, setSituacion] = useState('Todas')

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
    const cargar = async () => {
      try {
        const datos = await reporteInventario({ dias_vencimiento: DIAS_VENCIMIENTO_INICIAL })
        if (activo) setReporte(datos ?? {})
      } catch (err) {
        if (activo) setError(err.message || 'No se pudo generar el reporte.')
      } finally {
        if (activo) setCargando(false)
      }
    }
    cargar()
    return () => { activo = false }
  }, [])

  const valorizado = reporte.valorizado ?? []
  const vencimientos = reporte.vencimientos ?? []
  const valorizadoFiltrado = filtrarFilas(valorizado, texto)
  const vencimientosPorTexto = filtrarFilas(vencimientos, texto)
  const vencimientosFiltrados = situacion === 'Todas'
    ? vencimientosPorTexto
    : vencimientosPorTexto.filter((fila) => fila.situacion === situacion)

  const metadata = useMetadataReporte({
    filtros: [
      { etiqueta: 'Días de vencimiento', valor: diasVencimiento },
      { etiqueta: 'Situación', valor: situacion === 'Todas' ? '' : situacion },
      { etiqueta: 'Búsqueda', valor: texto },
    ],
  })

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Inventario valorizado</h1>
          <p className="module-subtitle">Consulte el reporte de inventario valorizado.</p>
        </div>
      </div>

      <ReportMetadata metadata={metadata} />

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
          <div className="form-group">
            <label htmlFor="filtro-producto-lote">Filtrar producto/lote</label>
            <input
              id="filtro-producto-lote"
              type="search"
              value={texto}
              onChange={(e) => setTexto(e.target.value)}
            />
          </div>
          <div className="form-group">
            <label htmlFor="situacion-vencimiento">Situación</label>
            <select
              id="situacion-vencimiento"
              value={situacion}
              onChange={(e) => setSituacion(e.target.value)}
            >
              <option value="Todas">Todas</option>
              <option value="Vencido">Vencido</option>
              <option value="Por vencer">Por vencer</option>
            </select>
          </div>
          <button
            type="button"
            className="btn"
            onClick={() => { setTexto(''); setSituacion('Todas') }}
            disabled={!texto && situacion === 'Todas'}
          >
            Limpiar
          </button>
          <ExportarReporte
            nombre="reporte-inventario"
            metadata={metadata}
            secciones={[
              {
                titulo: 'Inventario valorizado',
                filas: valorizadoFiltrado,
                etiquetas: {
                  producto: 'Producto',
                  marca: 'Marca',
                  presentacion: 'Presentación',
                  unidades: 'Unidades',
                  valor_al_costo: 'Valor al costo',
                  unidades_reservadas: 'Unidades reservadas',
                  unidades_disponibles: 'Unidades disponibles',
                  unidades_vencidas: 'Unidades vencidas',
                  unidades_bloqueadas: 'Unidades bloqueadas',
                  valor_vencido: 'Valor vencido',
                  valor_bloqueado: 'Valor bloqueado',
                },
                moneda: ['valor_al_costo', 'valor_vencido', 'valor_bloqueado'],
              },
              {
                titulo: 'Vencimientos',
                filas: vencimientosFiltrados,
                etiquetas: {
                  id_producto: 'ID producto',
                  nombre: 'Producto',
                  presentacion: 'Presentación',
                  id_lote: 'ID lote',
                  numero_lote: 'Número de lote',
                  fecha_vencimiento: 'Fecha de vencimiento',
                  cantidad: 'Cantidad',
                  dias_restantes: 'Días restantes',
                  situacion: 'Situación',
                },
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
          <p className="module-subtitle">{valorizadoFiltrado.length} de {valorizado.length} filas</p>
          <ReporteTabla
            titulo="Inventario valorizado"
            filas={valorizadoFiltrado}
            etiquetas={{
              producto: 'Producto',
              marca: 'Marca',
              presentacion: 'Presentación',
              unidades: 'Unidades',
              valor_al_costo: 'Valor al costo',
              unidades_reservadas: 'Unidades reservadas',
              unidades_disponibles: 'Unidades disponibles',
              unidades_vencidas: 'Unidades vencidas',
              unidades_bloqueadas: 'Unidades bloqueadas',
              valor_vencido: 'Valor vencido',
              valor_bloqueado: 'Valor bloqueado',
            }}
            moneda={['valor_al_costo', 'valor_vencido', 'valor_bloqueado']}
            metadata={metadata}
          />
          <p className="module-subtitle">{vencimientosFiltrados.length} de {vencimientos.length} filas</p>
          <ReporteTabla
            titulo="Vencimientos"
            filas={vencimientosFiltrados}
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
            metadata={metadata}
          />
        </>
      )}
    </div>
  )
}