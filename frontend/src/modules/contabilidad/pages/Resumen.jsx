import { useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { rangoSegunConfig, useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'
import { Aviso, Encabezado, Panel, Vacio } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { formatoFecha, formatoMonto, formatoPorcentaje } from '../formato.js'

const TIPOS = ['Activo', 'Pasivo', 'Patrimonio', 'Ingreso', 'Gasto']

export default function Resumen() {
  const navigate = useNavigate()
  const { config } = useConfigContabilidad()
  const rango = useMemo(
    () => rangoSegunConfig(config),
    [config.rangoReportes, config.anioFiscal, config.mesInicioFiscal],
  )

  const [datos, setDatos] = useState({ balance: [], asientos: [], cuentas: [], periodos: [], activos: [], modelos: [] })
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    Promise.all([
      contabilidadApi.balance(rango),
      contabilidadApi.listarAsientos(rango),
      contabilidadApi.listarCuentas({ solo_activas: 1 }),
      contabilidadApi.listarPeriodos({ anio: config.anioFiscal }),
      contabilidadApi.listarActivos({ solo_en_uso: 1 }),
      contabilidadApi.listarModelos({}),
    ])
      .then(([balance, asientos, cuentas, periodos, activos, modelos]) => {
        if (!activo) return
        setDatos({
          balance: Array.isArray(balance) ? balance : [],
          asientos: Array.isArray(asientos?.asientos) ? asientos.asientos : [],
          cuentas: Array.isArray(cuentas) ? cuentas : [],
          periodos: Array.isArray(periodos) ? periodos : [],
          activos: Array.isArray(activos) ? activos : [],
          modelos: Array.isArray(modelos) ? modelos : [],
        })
      })
      .catch((err) => {
        if (!activo) return
        setError(err?.message || 'No se pudo cargar el panel contable.')
      })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [rango, config.anioFiscal])

  const sumar = useMemo(() => (campo, tipos) => datos.balance
    .filter((fila) => !tipos || tipos.includes(fila.tipo))
    .reduce((total, fila) => total + Number(fila[campo] || 0), 0), [datos.balance])

  const ingresos = sumar('saldo_acreedor', ['Ingreso'])
  const gastos = sumar('saldo_deudor', ['Gasto'])
  const resultado = ingresos - gastos
  const totalDebe = sumar('total_debe')
  const totalHaber = sumar('total_haber')
  const diferencia = totalDebe - totalHaber

  const distribucion = useMemo(() => {
    const totales = TIPOS.map((tipo) => ({
      tipo,
      valor: datos.balance
        .filter((fila) => fila.tipo === tipo)
        .reduce((suma, fila) => suma + Number(fila.saldo_deudor || 0) + Number(fila.saldo_acreedor || 0), 0),
    }))
    const maximo = Math.max(...totales.map((item) => item.valor), 1)
    return totales.map((item) => ({ ...item, porcentaje: (item.valor / maximo) * 100 }))
  }, [datos.balance])

  const periodosCerrados = datos.periodos.filter((periodo) => periodo.estado === 'Cerrado').length
  const tiposModelo = [...new Set(datos.modelos.map((modelo) => modelo.tipo_operacion))]
  const modelosSinActiva = tiposModelo.filter((tipo) => !datos.modelos.some(
    (modelo) => modelo.tipo_operacion === tipo && modelo.estado === 'Activo',
  ))
  const pendientes = [
    {
      etiqueta: 'Asientos por contabilizar',
      valor: datos.asientos.filter((asiento) => asiento.estado === 'Pendiente').length,
      ruta: '/dashboard/contabilidad/asientos',
    },
    {
      etiqueta: 'Periodos abiertos del año',
      valor: datos.periodos.filter((periodo) => periodo.estado === 'Abierto').length,
      ruta: '/dashboard/contabilidad/periodos',
    },
    {
      etiqueta: 'Modelos sin versión activa',
      valor: modelosSinActiva.length,
      ruta: '/dashboard/contabilidad/modelos',
    },
  ]
  const columnas = useMemo(() => [
    { clave: 'id_asiento', titulo: 'N°', ancho: '70px', valor: (fila) => fila.id_asiento },
    { clave: 'fecha', titulo: 'Fecha', valor: (fila) => formatoFecha(fila.fecha) },
    { clave: 'tipo_origen', titulo: 'Origen', valor: (fila) => fila.tipo_origen },
    { clave: 'glosa', titulo: 'Glosa', valor: (fila) => fila.glosa || '-' },
    {
      clave: 'total_debe', titulo: 'Importe', alinear: 'num',
      valor: (fila) => Number(fila.total_debe || 0),
      render: (fila) => formatoMonto(fila.total_debe, config.moneda),
    },
    { clave: 'estado', titulo: 'Estado', valor: (fila) => fila.estado },
  ], [config.moneda])

  return (
    <div className="cont-page" data-farmacia={config.nombreFarmacia}>
      <Encabezado
        kicker="Panel contable"
        titulo={`Resumen de ${config.nombreFarmacia}`}
        descripcion={`Del ${formatoFecha(rango.desde)} al ${formatoFecha(rango.hasta)}. Los importes usan la moneda configurada para esta estación de trabajo.`}
        acciones={(
          <>
            <button type="button" className="cont-btn cont-btn-ghost" onClick={() => navigate('/dashboard/contabilidad/configuracion')}>Configurar</button>
            <button type="button" className="cont-btn cont-btn-primary" onClick={() => window.print()}>Imprimir panel</button>
          </>
        )}
      />

      {error && <Aviso>{error}</Aviso>}

      <div className="cont-kpis">
        <div className="cont-kpi"><span className="cont-kpi-label">Ingresos del periodo</span><span className="cont-kpi-value cont-pos">{formatoMonto(ingresos, config.moneda)}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Gastos del periodo</span><span className="cont-kpi-value cont-abs">{formatoMonto(gastos, config.moneda)}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Resultado</span><span className={`cont-kpi-value ${resultado >= 0 ? 'cont-pos' : 'cont-abs'}`}>{formatoMonto(resultado, config.moneda)}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Diferencia de balance</span><span className={`cont-kpi-value ${Math.abs(diferencia) < 0.01 ? 'cont-pos' : 'cont-abs'}`}>{formatoMonto(diferencia, config.moneda)}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Cuentas activas</span><span className="cont-kpi-value">{datos.cuentas.length}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Activos en uso</span><span className="cont-kpi-value">{datos.activos.length}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Periodos del año</span><span className="cont-kpi-value">{periodosCerrados}/{datos.periodos.length}</span></div>
      </div>

      <div className="cont-panel-grid">
        <Panel titulo="Distribución por tipo de cuenta" descripcion="Saldo absoluto según el balance de comprobación.">
          {cargando ? (
            <Vacio>Cargando distribución...</Vacio>
          ) : distribucion.every((item) => item.valor === 0) ? (
            <Vacio>Aún no hay saldos en el rango seleccionado.</Vacio>
          ) : (
            <div style={{ display: 'grid', gap: 12 }}>
              {distribucion.map((item) => (
                <div key={item.tipo}>
                  <div className="cont-barra-label">
                    <span>{item.tipo}</span>
                    <span>{formatoMonto(item.valor, config.moneda)} · {formatoPorcentaje(item.porcentaje)}</span>
                  </div>
                  <div className="cont-barra"><div className="cont-barra-fill" style={{ width: `${item.porcentaje}%` }} /></div>
                </div>
              ))}
            </div>
          )}
        </Panel>

        <Panel titulo="Accesos rápidos" descripcion="Operaciones habituales del cierre contable.">
          <div className="cont-acciones-rapidas">
            <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => navigate('/dashboard/contabilidad/asientos')}>Ver asientos</button>
            <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => navigate('/dashboard/contabilidad/periodos')}>Gestionar periodos</button>
            <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => navigate('/dashboard/contabilidad/balance')}>Balance completo</button>
            <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => navigate('/dashboard/contabilidad/activos')}>Activos fijos</button>
            <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => navigate('/dashboard/contabilidad/plan-cuentas')}>Plan de cuentas</button>
          </div>
          <div className="cont-notice" style={{ marginTop: 14 }}>
            El rango y la moneda se toman de la configuración guardada en este equipo. Puede cambiarlos en "Configuración"..
          </div>
        </Panel>
      </div>

      <Panel titulo="Pendientes del cierre" descripcion="Solo lectura. Se actualiza con los datos ya consultados en este panel.">
        <div className="cont-acciones-rapidas">
          {pendientes.map((item) => (
            <button key={item.etiqueta} type="button" className="cont-btn cont-btn-ghost cont-btn-small"
              onClick={() => navigate(item.ruta)}>
              {item.etiqueta}: <strong>{item.valor}</strong>
            </button>
          ))}
        </div>
        <div className="cont-notice" style={{ marginTop: 12 }}>
          Los importes de este panel están expresados en bolivianos (Bs.).
        </div>
      </Panel>

      <Panel titulo="Últimos asientos" descripcion="Asientos contabilizados en el rango configurado." sinEspacio>
        <TablaDatos
          columnas={columnas}
          filas={datos.asientos}
          tamano={Math.min(config.filasPorPagina, 8)}
          titulo="asientos"
          archivo="resumen_asientos.csv"
          imprimir
          compacto={config.compacto}
          cargando={cargando}
          vacio="No hay asientos en el rango seleccionado."
          pie={datos.asientos.length > 0 ? (
            <>
              <td colSpan={4}>Total del rango</td>
              <td className="cont-num">{formatoMonto(totalDebe, config.moneda)}</td>
              <td />
            </>
          ) : undefined}
        />
      </Panel>
    </div>
  )
}
