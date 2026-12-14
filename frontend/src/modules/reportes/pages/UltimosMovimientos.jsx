import { useEffect, useState } from 'react'
import ReporteTabla from '../components/ReporteTabla.jsx'
import ExportarReporte from '../components/ExportarReporte.jsx'
import ReportMetadata from '../components/ReportMetadata.jsx'
import { useMetadataReporte } from '../useMetadataReporte.js'
import { ultimosMovimientos } from '../services/reportesService.js'

const ETIQUETAS = {
  modulo: 'Módulo',
  tipo: 'Tipo',
  id_registro: 'ID',
  fecha: 'Fecha',
  referencia: 'Referencia',
  monto: 'Monto',
  estado: 'Estado',
  usuario: 'Usuario',
}

const CAMPOS_MONEDA = ['monto']

// Rango de un mes hacia atrás: por defecto se ve el último movimiento.
function haceUnMes() {
  const hasta = new Date()
  const desde = new Date(hasta.getFullYear(), hasta.getMonth() - 1, hasta.getDate())
  const iso = (f) => `${f.getFullYear()}-${String(f.getMonth() + 1).padStart(2, '0')}-${String(f.getDate()).padStart(2, '0')}`
  return { desde: iso(desde), hasta: iso(hasta) }
}

export default function UltimosMovimientos() {
  const [filtros, setFiltros] = useState({ desde: '', hasta: '' })
  const [datos, setDatos] = useState({ ultimoPorModulo: [], recientes: [] })
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')

  const buscar = async (rango = filtros) => {
    if (rango.desde && rango.hasta && rango.desde > rango.hasta) {
      setError('La fecha inicial no puede ser posterior a la fecha final.')
      return
    }
    setCargando(true)
    setError('')
    try {
      const respuesta = await ultimosMovimientos(rango)
      setDatos({
        ultimoPorModulo: respuesta?.ultimoPorModulo ?? [],
        recientes: respuesta?.recientes ?? [],
      })
    } catch (err) {
      setError(err.message || 'No se pudieron cargar los movimientos.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    buscar({ desde: '', hasta: '' })
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const cambiarFiltro = (e) => {
    const { name, value } = e.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  const usarMesAnterior = () => {
    const rango = haceUnMes()
    setFiltros(rango)
    buscar(rango)
  }

  const limpiar = () => {
    setFiltros({ desde: '', hasta: '' })
    buscar({ desde: '', hasta: '' })
  }

  const metadata = useMetadataReporte({
    desde: filtros.desde,
    hasta: filtros.hasta,
    rango: !filtros.desde && !filtros.hasta ? 'Sin fechas: último movimiento de cada módulo' : undefined,
  })

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Reportes operativos</p>
          <h1>Últimos movimientos</h1>
          <p className="module-subtitle">
            El movimiento más reciente de cada módulo (ventas, compras, caja, tesorería, inventario y gastos).
            Sin fechas se muestra lo último registrado; con fechas, el último movimiento dentro de ese rango.
          </p>
        </div>
      </div>

      <ReportMetadata metadata={metadata} />

      <div className="toolbar" style={{ marginBottom: '16px' }}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="mov-desde">Desde (opcional)</label>
            <input id="mov-desde" name="desde" type="date" value={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="mov-hasta">Hasta (opcional)</label>
            <input id="mov-hasta" name="hasta" type="date" value={filtros.hasta} min={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <button type="button" className="btn btn-primary" onClick={() => buscar()} disabled={cargando}>
            {cargando ? 'Buscando...' : 'Buscar'}
          </button>
          <button type="button" className="btn" onClick={usarMesAnterior} disabled={cargando}>
            Último mes
          </button>
          <button type="button" className="btn" onClick={limpiar} disabled={cargando || (!filtros.desde && !filtros.hasta)}>
            Limpiar
          </button>
          <ExportarReporte
            nombre="reporte-ultimos-movimientos"
            metadata={metadata}
            secciones={[
              { titulo: 'Último movimiento por módulo', filas: datos.ultimoPorModulo, etiquetas: ETIQUETAS, moneda: CAMPOS_MONEDA },
              { titulo: 'Movimientos recientes', filas: datos.recientes, etiquetas: ETIQUETAS, moneda: CAMPOS_MONEDA },
            ]}
          />
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando movimientos...</div>
      ) : (
        <>
          <ReporteTabla
            titulo="Último movimiento por módulo"
            filas={datos.ultimoPorModulo}
            etiquetas={ETIQUETAS}
            moneda={CAMPOS_MONEDA}
            metadata={metadata}
          />
          <ReporteTabla
            titulo="Movimientos recientes"
            filas={datos.recientes}
            etiquetas={ETIQUETAS}
            moneda={CAMPOS_MONEDA}
            tamanoPagina={20}
            metadata={metadata}
          />
        </>
      )}
    </div>
  )
}
