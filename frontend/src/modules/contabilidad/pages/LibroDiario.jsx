import { useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { rangoSegunConfig, useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'
import { Aviso, Campo, Encabezado, Panel } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { formatoFecha, formatoMonto } from '../formato.js'

export default function LibroDiario() {
  const { config } = useConfigContabilidad()
  const [rango, setRango] = useState(() => rangoSegunConfig(config))
  const [filas, setFilas] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  async function cargar() {
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.libroDiario(rango)
      setFilas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar el libro diario.')
      setFilas([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [rango.desde, rango.hasta])

  const debe = filas.reduce((suma, fila) => suma + Number(fila.debe || 0), 0)
  const haber = filas.reduce((suma, fila) => suma + Number(fila.haber || 0), 0)

  const columnas = useMemo(() => [
    { clave: 'fecha', titulo: 'Fecha', ancho: '110px', valor: (fila) => formatoFecha(fila.fecha) },
    { clave: 'id_asiento', titulo: 'Asiento', ancho: '90px' },
    { clave: 'glosa', titulo: 'Glosa', valor: (fila) => fila.glosa || '-' },
    { clave: 'codigo', titulo: 'Código', ancho: '100px', ocultar: !config.mostrarCodigos },
    { clave: 'cuenta', titulo: 'Cuenta' },
    {
      clave: 'debe', titulo: 'Debe', alinear: 'num',
      valor: (fila) => Number(fila.debe || 0),
      render: (fila) => Number(fila.debe) ? formatoMonto(fila.debe, config.moneda) : '-',
    },
    {
      clave: 'haber', titulo: 'Haber', alinear: 'num',
      valor: (fila) => Number(fila.haber || 0),
      render: (fila) => Number(fila.haber) ? formatoMonto(fila.haber, config.moneda) : '-',
    },
  ], [config.moneda, config.mostrarCodigos])

  const meta = useMemo(() => ({
    Farmacia: config.nombreFarmacia,
    Desde: formatoFecha(rango.desde),
    Hasta: formatoFecha(rango.hasta),
    Moneda: config.moneda,
  }), [config.nombreFarmacia, config.moneda, rango])

  return (
    <div className="cont-page" data-farmacia={config.nombreFarmacia}>
      <Encabezado
        titulo="Libro diario"
        descripcion="Detalle cronológico de todas las líneas de los asientos contabilizados en el rango seleccionado."
        acciones={(
          <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => setRango(rangoSegunConfig(config))}>
            Rango preferido
          </button>
        )}
      />

      {error && <Aviso>{error}</Aviso>}

      <Panel titulo="Movimientos del periodo" sinEspacio>
        <div className="cont-toolbar cont-print-hide">
          <Campo etiqueta="Desde" htmlFor="cont-diario-desde">
            <input id="cont-diario-desde" className="cont-input" type="date" value={rango.desde}
              onChange={(e) => setRango({ ...rango, desde: e.target.value })} />
          </Campo>
          <Campo etiqueta="Hasta" htmlFor="cont-diario-hasta">
            <input id="cont-diario-hasta" className="cont-input" type="date" value={rango.hasta}
              onChange={(e) => setRango({ ...rango, hasta: e.target.value })} />
          </Campo>
        </div>
        <TablaDatos
          columnas={columnas}
          filas={filas}
          idFila={(fila, indice) => `${fila.id_asiento}-${fila.codigo}-${indice}`}
          tamano={config.filasPorPagina}
          titulo="movimientos"
          archivo="libro_diario"
          meta={meta}
          imprimir
          compacto={config.compacto}
          cargando={cargando}
          vacio="No hay movimientos en el rango indicado."
          pie={filas.length > 0 ? (
            <>
              <td colSpan={config.mostrarCodigos ? 5 : 4}>Totales del rango</td>
              <td className="cont-num">{formatoMonto(debe, config.moneda)}</td>
              <td className="cont-num">{formatoMonto(haber, config.moneda)}</td>
            </>
          ) : undefined}
        />
      </Panel>
    </div>
  )
}
