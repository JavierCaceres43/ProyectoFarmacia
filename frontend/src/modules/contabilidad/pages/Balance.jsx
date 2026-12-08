import { useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { rangoSegunConfig, useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'
import { Aviso, Campo, Encabezado, Panel } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { formatoMonto } from '../formato.js'

export default function Balance() {
  const { config } = useConfigContabilidad()
  const [rango, setRango] = useState(() => rangoSegunConfig(config))
  const [filas, setFilas] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  async function cargar() {
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.balance(rango)
      setFilas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar el balance de comprobación.')
      setFilas([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [rango.desde, rango.hasta])

  const totalDebe = filas.reduce((suma, fila) => suma + Number(fila.total_debe || 0), 0)
  const totalHaber = filas.reduce((suma, fila) => suma + Number(fila.total_haber || 0), 0)
  const saldoDeudor = filas.reduce((suma, fila) => suma + Number(fila.saldo_deudor || 0), 0)
  const saldoAcreedor = filas.reduce((suma, fila) => suma + Number(fila.saldo_acreedor || 0), 0)
  const cuadra = Math.abs(totalDebe - totalHaber) < 0.01

  const columnas = useMemo(() => {
    const base = [
      { clave: 'codigo', titulo: 'Código', ancho: '100px', ocultar: !config.mostrarCodigos },
      { clave: 'nombre', titulo: 'Cuenta' },
      { clave: 'tipo', titulo: 'Tipo' },
    ]
    const importes = ['total_debe', 'total_haber', 'saldo_deudor', 'saldo_acreedor'].map((clave, indice) => ({
      clave,
      titulo: ['Debe', 'Haber', 'Saldo deudor', 'Saldo acreedor'][indice],
      alinear: 'num',
      valor: (fila) => Number(fila[clave] || 0),
      render: (fila) => formatoMonto(fila[clave], config.moneda),
    }))
    return [...base, ...importes]
  }, [config.moneda, config.mostrarCodigos])

  const meta = useMemo(() => ({
    Farmacia: config.nombreFarmacia,
    Desde: rango.desde,
    Hasta: rango.hasta,
    Moneda: config.moneda,
    Estado: cuadra ? 'Balance cuadrado' : 'Balance descuadrado',
  }), [config, rango, cuadra])

  return (
    <div className="cont-page" data-farmacia={config.nombreFarmacia}>
      <Encabezado
        titulo="Balance de comprobación"
        descripcion="Suma de debe y haber por cuenta en el rango seleccionado. Permite verificar que los asientos cuadran."
        acciones={(
          <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => setRango(rangoSegunConfig(config))}>
            Rango preferido
          </button>
        )}
      />

      {error && <Aviso>{error}</Aviso>}

      <div className="cont-kpis">
        <div className="cont-kpi"><span className="cont-kpi-label">Total debe</span><span className="cont-kpi-value">{formatoMonto(totalDebe, config.moneda)}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Total haber</span><span className="cont-kpi-value">{formatoMonto(totalHaber, config.moneda)}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Diferencia</span><span className={`cont-kpi-value ${cuadra ? 'cont-pos' : 'cont-abs'}`}>{formatoMonto(totalDebe - totalHaber, config.moneda)}</span></div>
      </div>
      {!cargando && !cuadra && filas.length > 0 && (
        <Aviso>El balance no cuadra: hay una diferencia de {formatoMonto(totalDebe - totalHaber, config.moneda)}.</Aviso>
      )}

      <Panel titulo="Resumen por cuenta" sinEspacio>
        <div className="cont-toolbar cont-print-hide">
          <Campo etiqueta="Desde" htmlFor="cont-balance-desde">
            <input id="cont-balance-desde" className="cont-input" type="date" value={rango.desde}
              onChange={(e) => setRango({ ...rango, desde: e.target.value })} />
          </Campo>
          <Campo etiqueta="Hasta" htmlFor="cont-balance-hasta">
            <input id="cont-balance-hasta" className="cont-input" type="date" value={rango.hasta}
              onChange={(e) => setRango({ ...rango, hasta: e.target.value })} />
          </Campo>
        </div>
        <TablaDatos
          columnas={columnas}
          filas={filas}
          idFila={(fila) => fila.codigo}
          tamano={config.filasPorPagina}
          titulo="cuentas"
          archivo="balance_comprobación"
          meta={meta}
          imprimir
          compacto={config.compacto}
          cargando={cargando}
          vacio="No hay movimientos en el rango indicado."
          pie={filas.length > 0 ? (
            <>
              <td colSpan={config.mostrarCodigos ? 3 : 2}>Totales</td>
              <td className="cont-num">{formatoMonto(totalDebe, config.moneda)}</td>
              <td className="cont-num">{formatoMonto(totalHaber, config.moneda)}</td>
              <td className="cont-num">{formatoMonto(saldoDeudor, config.moneda)}</td>
              <td className="cont-num">{formatoMonto(saldoAcreedor, config.moneda)}</td>
            </>
          ) : undefined}
        />
      </Panel>
    </div>
  )
}
