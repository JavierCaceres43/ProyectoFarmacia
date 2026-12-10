import { useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { rangoSegunConfig, useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'
import { Aviso, Campo, Encabezado, Panel } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { formatoMonto } from '../formato.js'

function neto(fila) {
  const deudor = Number(fila.saldo_deudor || 0)
  const acreedor = Number(fila.saldo_acreedor || 0)
  if (['Activo', 'Gasto'].includes(fila.tipo)) return deudor - acreedor
  return acreedor - deudor
}

export default function BalanceGeneral() {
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
      setError(err?.message || 'No se pudo cargar el balance general.')
      setFilas([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [rango.desde, rango.hasta])

  const grupos = useMemo(() => {
    const porTipo = (tipos) => filas
      .filter((f) => tipos.includes(f.tipo))
      .map((f) => ({ ...f, saldo: neto(f) }))
      .filter((f) => Math.abs(f.saldo) > 0.0001)

    const activos = porTipo(['Activo'])
    const pasivos = porTipo(['Pasivo'])
    const patrimonio = porTipo(['Patrimonio'])
    const ingresos = filas.filter((f) => f.tipo === 'Ingreso').reduce((s, f) => s + neto(f), 0)
    const gastos = filas.filter((f) => f.tipo === 'Gasto').reduce((s, f) => s + neto(f), 0)
    const resultado = ingresos - gastos

    const totalActivos = activos.reduce((s, f) => s + f.saldo, 0)
    const totalPasivos = pasivos.reduce((s, f) => s + f.saldo, 0)
    const totalPatrimonio = patrimonio.reduce((s, f) => s + f.saldo, 0) + resultado
    return { activos, pasivos, patrimonio, ingresos, gastos, resultado, totalActivos, totalPasivos, totalPatrimonio }
  }, [filas])

  const cuadra = Math.abs(grupos.totalActivos - (grupos.totalPasivos + grupos.totalPatrimonio)) < 0.01
  const hayDatos = filas.length > 0

  const columnas = useMemo(() => [
    { clave: 'codigo', titulo: 'Código', ancho: '110px', ocultar: !config.mostrarCodigos },
    { clave: 'nombre', titulo: 'Cuenta' },
    {
      clave: 'saldo', titulo: 'Saldo (Bs.)', alinear: 'num',
      valor: (fila) => Number(fila.saldo || 0),
      render: (fila) => formatoMonto(fila.saldo, config.moneda),
    },
  ], [config.mostrarCodigos, config.moneda])

  const meta = useMemo(() => ({
    Farmacia: config.nombreFarmacia,
    Reporte: 'Balance general (Estado de situación financiera)',
    Desde: rango.desde,
    Hasta: rango.hasta,
    Moneda: config.moneda,
  }), [config.nombreFarmacia, config.moneda, rango])

  const Seccion = ({ titulo, descripcion, items, total, tono }) => (
    <Panel titulo={titulo} descripcion={descripcion} sinEspacio>
      <TablaDatos
        columnas={columnas}
        filas={items}
        idFila={(fila) => fila.codigo}
        tamano={config.filasPorPagina}
        titulo={titulo.toLowerCase()}
        archivo={`balance_general_${titulo.toLowerCase().replace(/\s+/g, '_')}`}
        meta={meta}
        imprimir
        compacto={config.compacto}
        cargando={cargando}
        vacio={`No hay cuentas de ${titulo.toLowerCase()} con saldo en este periodo.`}
        pie={(
          <>
            <td colSpan={config.mostrarCodigos ? 2 : 1}>Total {titulo.toLowerCase()}</td>
            <td className={`cont-num ${tono || ''}`}>{formatoMonto(total, config.moneda)}</td>
          </>
        )}
      />
    </Panel>
  )

  return (
    <div className="cont-page" data-farmacia={config.nombreFarmacia}>
      <Encabezado
        titulo="Balance general"
        descripcion="Muestra lo que la farmacia tiene (activos), lo que debe (pasivos) y lo que le pertenece (patrimonio) a una fecha de corte. También llamado estado de situación financiera."
        acciones={(
          <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => setRango(rangoSegunConfig(config))}>
            Rango preferido
          </button>
        )}
      />

      {error && <Aviso>{error}</Aviso>}

      <Panel titulo="¿Cómo se lee?" descripcion="El balance general se basa en una regla simple: lo que la farmacia tiene se financia con deudas o con capital propio.">
        <div className="cont-kpis">
          <div className="cont-kpi">
            <span className="cont-kpi-label">Lo que tiene (Activos)</span>
            <span className="cont-kpi-value">{formatoMonto(grupos.totalActivos, config.moneda)}</span>
            <small style={{ color: '#64748b' }}>Efectivo, bancos, inventario, bienes.</small>
          </div>
          <div className="cont-kpi">
            <span className="cont-kpi-label">Lo que debe (Pasivos)</span>
            <span className="cont-kpi-value">{formatoMonto(grupos.totalPasivos, config.moneda)}</span>
            <small style={{ color: '#64748b' }}>Deudas con proveedores u obligaciones.</small>
          </div>
          <div className="cont-kpi">
            <span className="cont-kpi-label">Lo que le pertenece (Patrimonio)</span>
            <span className="cont-kpi-value">{formatoMonto(grupos.totalPatrimonio, config.moneda)}</span>
            <small style={{ color: '#64748b' }}>Capital + resultado del ejercicio.</small>
          </div>
        </div>
        <div className={cuadra ? 'cont-notice' : 'cont-error'} style={{ marginTop: 14 }}>
          <strong>Ecuación contable:</strong> Activo ({formatoMonto(grupos.totalActivos, config.moneda)}) = Pasivo ({formatoMonto(grupos.totalPasivos, config.moneda)}) + Patrimonio ({formatoMonto(grupos.totalPatrimonio, config.moneda)})
          {hayDatos && (cuadra
            ? ' — El balance cuadra correctamente.'
            : ` — Hay una diferencia de ${formatoMonto(grupos.totalActivos - (grupos.totalPasivos + grupos.totalPatrimonio), config.moneda)}. Revise los asientos.`)}
        </div>
      </Panel>

      <Panel titulo="Periodo del reporte" sinEspacio>
        <div className="cont-toolbar cont-print-hide">
          <Campo etiqueta="Desde" htmlFor="bg-desde">
            <input id="bg-desde" className="cont-input" type="date" value={rango.desde} onChange={(e) => setRango({ ...rango, desde: e.target.value })} />
          </Campo>
          <Campo etiqueta="Hasta (fecha de corte)" htmlFor="bg-hasta">
            <input id="bg-hasta" className="cont-input" type="date" value={rango.hasta} onChange={(e) => setRango({ ...rango, hasta: e.target.value })} />
          </Campo>
        </div>
      </Panel>

      <Seccion titulo="Activos" descripcion="Bienes y derechos de la farmacia (caja, bancos, inventario, equipos)." items={grupos.activos} total={grupos.totalActivos} />
      <Seccion titulo="Pasivos" descripcion="Deudas y obligaciones pendientes de pago." items={grupos.pasivos} total={grupos.totalPasivos} />

      <Panel titulo="Patrimonio" descripcion="Capital de la farmacia más el resultado acumulado del periodo." sinEspacio>
        <TablaDatos
          columnas={columnas}
          filas={grupos.patrimonio}
          idFila={(fila) => fila.codigo}
          tamano={config.filasPorPagina}
          titulo="patrimonio"
          archivo="balance_general_patrimonio"
          meta={meta}
          imprimir
          compacto={config.compacto}
          cargando={cargando}
          vacio="No hay cuentas de patrimonio con saldo en este periodo."
          pie={(
            <>
              <td colSpan={config.mostrarCodigos ? 2 : 1}>
                <div>Resultado del ejercicio (ingresos - gastos)</div>
                <div style={{ fontSize: 12, color: '#64748b', fontWeight: 400 }}>
                  Ingresos {formatoMonto(grupos.ingresos, config.moneda)} - Gastos {formatoMonto(grupos.gastos, config.moneda)}
                </div>
              </td>
              <td className={`cont-num ${grupos.resultado >= 0 ? 'cont-pos' : 'cont-abs'}`}>{formatoMonto(grupos.resultado, config.moneda)}</td>
            </>
          )}
        />
        <div style={{ padding: '12px 18px', borderTop: '1px solid #e8ecf3', background: '#f8fafc', display: 'flex', justifyContent: 'space-between', gap: 12, fontWeight: 700 }}>
          <span>Total patrimonio (incluye resultado)</span>
          <span className="cont-num">{formatoMonto(grupos.totalPatrimonio, config.moneda)}</span>
        </div>
      </Panel>
    </div>
  )
}
