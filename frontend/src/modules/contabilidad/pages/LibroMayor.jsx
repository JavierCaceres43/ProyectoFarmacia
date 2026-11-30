import { useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { rangoSegunConfig, useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'
import { Aviso, Campo, Encabezado, Panel } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { formatoFecha, formatoMonto } from '../formato.js'

export default function LibroMayor() {
  const { config } = useConfigContabilidad()
  const [cuentas, setCuentas] = useState([])
  const [idCuenta, setIdCuenta] = useState('')
  const [rango, setRango] = useState(() => rangoSegunConfig(config))
  const [filas, setFilas] = useState([])
  const [cargando, setCargando] = useState(false)
  const [cargandoCuentas, setCargandoCuentas] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    setCargandoCuentas(true)
    contabilidadApi.listarCuentas({ solo_activas: 1 })
      .then((datos) => {
        const lista = Array.isArray(datos) ? datos : []
        setCuentas(lista)
        if (lista.length) setIdCuenta(String(lista[0].id_cuenta))
      })
      .catch((err) => setError(err?.message || 'No se pudo cargar el plan de cuentas.'))
      .finally(() => setCargandoCuentas(false))
  }, [])

  async function cargar() {
    if (!idCuenta) return
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.libroMayor({
        id_cuenta: idCuenta,
        desde: rango.desde,
        hasta: rango.hasta,
      })
      setFilas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar el libro mayor.')
      setFilas([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [idCuenta, rango.desde, rango.hasta])

  const cuenta = cuentas.find((item) => String(item.id_cuenta) === String(idCuenta))
  const debe = filas.reduce((suma, fila) => suma + Number(fila.debe || 0), 0)
  const haber = filas.reduce((suma, fila) => suma + Number(fila.haber || 0), 0)
  const saldo = filas.length ? filas[filas.length - 1].saldo : 0

  const columnas = useMemo(() => [
    { clave: 'fecha', titulo: 'Fecha', ancho: '110px', valor: (fila) => formatoFecha(fila.fecha) },
    { clave: 'id_asiento', titulo: 'Asiento', ancho: '90px' },
    { clave: 'glosa', titulo: 'Glosa', valor: (fila) => fila.glosa || '-' },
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
    {
      clave: 'saldo', titulo: 'Saldo', alinear: 'num',
      valor: (fila) => Number(fila.saldo || 0),
      render: (fila) => formatoMonto(fila.saldo, config.moneda),
    },
  ], [config.moneda])

  const meta = useMemo(() => ({
    Farmacia: config.nombreFarmacia,
    Cuenta: cuenta ? `${cuenta.codigo} · ${cuenta.nombre}` : '-',
    Desde: rango.desde,
    Hasta: rango.hasta,
    Moneda: config.moneda,
  }), [config, cuenta, rango])

  return (
    <div className="cont-page" data-farmacia={config.nombreFarmacia}>
      <Encabezado
        titulo="Libro mayor"
        descripcion="Movimientos y saldo acumulado de una cuenta, según su naturaleza deudora o acreedora."
        acciones={(
          <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => setRango(rangoSegunConfig(config))}>
            Rango preferido
          </button>
        )}
      />

      {error && <Aviso>{error}</Aviso>}

      <Panel titulo={cuenta ? `${cuenta.codigo} · ${cuenta.nombre}` : 'Seleccione una cuenta'} sinEspacio>
        <div className="cont-toolbar cont-print-hide">
          <Campo etiqueta="Cuenta" htmlFor="cont-mayor-cuenta">
            <select id="cont-mayor-cuenta" className="cont-select" value={idCuenta} disabled={cargandoCuentas}
              onChange={(e) => setIdCuenta(e.target.value)}>
              <option value="">Seleccione...</option>
              {cuentas.map((item) => (
                <option key={item.id_cuenta} value={item.id_cuenta}>{item.codigo} · {item.nombre}</option>
              ))}
            </select>
          </Campo>
          <Campo etiqueta="Desde" htmlFor="cont-mayor-desde">
            <input id="cont-mayor-desde" className="cont-input" type="date" value={rango.desde}
              onChange={(e) => setRango({ ...rango, desde: e.target.value })} />
          </Campo>
          <Campo etiqueta="Hasta" htmlFor="cont-mayor-hasta">
            <input id="cont-mayor-hasta" className="cont-input" type="date" value={rango.hasta}
              onChange={(e) => setRango({ ...rango, hasta: e.target.value })} />
          </Campo>
        </div>
        <TablaDatos
          columnas={columnas}
          filas={filas}
          idFila={(fila, indice) => `${fila.id_asiento}-${fila.fecha}-${indice}`}
          tamano={config.filasPorPagina}
          titulo="movimientos"
          archivo={`libro_mayor_${cuenta?.codigo || 'cuenta'}`}
          meta={meta}
          imprimir
          compacto={config.compacto}
          cargando={cargando || cargandoCuentas}
          vacio={idCuenta ? 'No hay movimientos para esta cuenta en el rango indicado.' : 'Seleccione una cuenta para ver el libro mayor.'}
          pie={filas.length > 0 ? (
            <>
              <td colSpan={3}>Totales y saldo final</td>
              <td className="cont-num">{formatoMonto(debe, config.moneda)}</td>
              <td className="cont-num">{formatoMonto(haber, config.moneda)}</td>
              <td className="cont-num">{formatoMonto(saldo, config.moneda)}</td>
            </>
          ) : undefined}
        />
      </Panel>
    </div>
  )
}
