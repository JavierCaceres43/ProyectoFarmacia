import { useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { anioActual, hoy, MESES } from '../constantes.js'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { Aviso, Campo, Encabezado, Estado, Modal, Panel } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'
import { formatoFecha, formatoMonto } from '../formato.js'

const ACTIVO_VACIO = { descripcion: '', costo: '', fecha_adquisicion: hoy(), vida_util_meses: '', id_detalle_compra: '' }

export default function ActivosFijos() {
  const { tienePermiso } = useAuth()
  const { config } = useConfigContabilidad()
  const puedeGestionar = tienePermiso('ACTIVOS_GESTIONAR')

  const [soloEnUso, setSoloEnUso] = useState(true)
  const [activos, setActivos] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [modal, setModal] = useState(null)
  const [activo, setActivo] = useState({ ...ACTIVO_VACIO })
  const [depreciacion, setDepreciacion] = useState(() => ({ anio: anioActual(), mes: Number(hoy().slice(5, 7)) }))
  const [baja, setBaja] = useState(null)
  const [motivo, setMotivo] = useState('')
  const [guardando, setGuardando] = useState(false)

  async function cargar() {
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.listarActivos({ solo_en_uso: soloEnUso ? 1 : 0 })
      setActivos(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar los activos fijos.')
      setActivos([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [soloEnUso])

  function abrir(tipo) {
    setError('')
    setAviso('')
    setMotivo('')
    if (tipo === 'registrar') setActivo({ ...ACTIVO_VACIO })
    setModal(tipo)
  }

  async function guardarActivo(evento) {
    evento.preventDefault()
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.registrarActivo({
        descripcion: activo.descripcion,
        costo: Number(activo.costo),
        fecha_adquisicion: activo.fecha_adquisicion,
        vida_util_meses: Number(activo.vida_util_meses),
        id_detalle_compra: activo.id_detalle_compra ? Number(activo.id_detalle_compra) : null,
      })
      setModal(null)
      setAviso('Activo fijo registrado correctamente.')
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo registrar el activo.')
    } finally {
      setGuardando(false)
    }
  }

  async function calcularDepreciacion(evento) {
    evento.preventDefault()
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.calcularDepreciacion({
        anio: Number(depreciacion.anio),
        mes: Number(depreciacion.mes),
      })
      setModal(null)
      setAviso(`Depreciación de ${MESES[depreciacion.mes - 1]} ${depreciacion.anio} calculada y contabilizada.`)
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo calcular la depreciación.')
    } finally {
      setGuardando(false)
    }
  }

  async function confirmarBaja() {
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.darBajaActivo(baja.id_activo, motivo)
      setBaja(null)
      setMotivo('')
      setAviso('Activo dado de baja correctamente.')
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo dar de baja el activo.')
    } finally {
      setGuardando(false)
    }
  }

  const valor = activos.reduce((suma, fila) => suma + Number(fila.valor_en_libros || 0), 0)

  const columnas = useMemo(() => [
    { clave: 'descripcion', titulo: 'Activo' },
    { clave: 'fecha_adquisicion', titulo: 'Adquisición', valor: (fila) => formatoFecha(fila.fecha_adquisicion) },
    {
      clave: 'costo', titulo: 'Costo', alinear: 'num',
      valor: (fila) => Number(fila.costo || 0),
      render: (fila) => formatoMonto(fila.costo, config.moneda),
    },
    {
      clave: 'vida_util_meses', titulo: 'Vida útil', alinear: 'num',
      valor: (fila) => Number(fila.vida_util_meses || 0),
      render: (fila) => `${fila.vida_util_meses} meses`,
    },
    {
      clave: 'depreciacion_acumulada', titulo: 'Dep. acumulada', alinear: 'num',
      valor: (fila) => Number(fila.depreciacion_acumulada || 0),
      render: (fila) => formatoMonto(fila.depreciacion_acumulada, config.moneda),
    },
    {
      clave: 'valor_en_libros', titulo: 'Valor en libros', alinear: 'num',
      valor: (fila) => Number(fila.valor_en_libros || 0),
      render: (fila) => formatoMonto(fila.valor_en_libros, config.moneda),
    },
    { clave: 'estado', titulo: 'Estado', valor: (fila) => fila.estado, render: (fila) => <Estado valor={fila.estado} /> },
    ...(puedeGestionar ? [{
      clave: 'accion', titulo: 'Acción', alinear: 'der', valor: (fila) => fila.estado,
      render: (fila) => fila.estado === 'EnUso' && (
        <button
          type="button"
          className="cont-btn cont-btn-danger cont-btn-small"
          disabled={guardando}
          onClick={() => { setError(''); setBaja(fila); setMotivo('') }}
        >
          Dar de baja
        </button>
      ),
    }] : []),
  ], [config.moneda, puedeGestionar, guardando])

  return (
    <div className="cont-page">
      <Encabezado
        titulo="Activos fijos"
        descripcion="Registro, depreciación en línea recta y baja de bienes durables. La depreciación genera un asiento contable por mes."
        acciones={puedeGestionar && (
          <>
            <button type="button" className="cont-btn cont-btn-ghost" disabled={guardando} onClick={() => abrir('depreciacion')}>Calcular depreciación</button>
            <button type="button" className="cont-btn cont-btn-primary" disabled={guardando} onClick={() => abrir('registrar')}>Nuevo activo</button>
          </>
        )}
      />

      {error && <Aviso>{error}</Aviso>}
      {aviso && <Aviso tipo="ok">{aviso}</Aviso>}

      <div className="cont-kpis">
        <div className="cont-kpi"><span className="cont-kpi-label">Activos listados</span><span className="cont-kpi-value">{activos.length}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Valor en libros</span><span className="cont-kpi-value">{formatoMonto(valor, config.moneda)}</span></div>
      </div>

      <Panel titulo="Inventario de activos" sinEspacio>
        <div className="cont-toolbar">
          <label className="cont-check">
            <input type="checkbox" checked={soloEnUso} onChange={(e) => setSoloEnUso(e.target.checked)} />
            Solo en uso
          </label>
        </div>
        <TablaDatos
          columnas={columnas}
          filas={activos}
          idFila={(fila) => fila.id_activo}
          tamano={config.filasPorPagina}
          titulo="activos"
          archivo="activos_fijos.csv"
          imprimir
          compacto={config.compacto}
          cargando={cargando}
          vacio="No hay activos para la selección actual."
          pie={activos.length > 0 ? (
            <>
              <td colSpan={5}>Total</td>
              <td className="cont-num">{formatoMonto(valor, config.moneda)}</td>
              {puedeGestionar && <td />}
            </>
          ) : undefined}
        />
      </Panel>

      {modal === 'registrar' && (
        <Modal
          titulo="Nuevo activo fijo"
          onCerrar={() => setModal(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setModal(null)}>Cancelar</button>
              <button type="submit" form="cont-form-activo" className="cont-btn cont-btn-primary" disabled={guardando}>Guardar</button>
            </>
          }
        >
          <form id="cont-form-activo" className="cont-form-grid" onSubmit={guardarActivo}>
            <Campo etiqueta="Descripción" htmlFor="cont-activo-descripcion" className="cont-field-full">
              <input id="cont-activo-descripcion" className="cont-input" maxLength={150} required value={activo.descripcion}
                onChange={(e) => setActivo({ ...activo, descripcion: e.target.value })} />
            </Campo>
            <Campo etiqueta="Costo" htmlFor="cont-activo-costo">
              <input id="cont-activo-costo" className="cont-input" type="number" min="0.01" step="0.01" required value={activo.costo}
                onChange={(e) => setActivo({ ...activo, costo: e.target.value })} />
            </Campo>
            <Campo etiqueta="Fecha de adquisición" htmlFor="cont-activo-fecha">
              <input id="cont-activo-fecha" className="cont-input" type="date" required value={activo.fecha_adquisicion}
                onChange={(e) => setActivo({ ...activo, fecha_adquisicion: e.target.value })} />
            </Campo>
            <Campo etiqueta="Vida útil (meses)" htmlFor="cont-activo-vida">
              <input id="cont-activo-vida" className="cont-input" type="number" min="1" required value={activo.vida_util_meses}
                onChange={(e) => setActivo({ ...activo, vida_util_meses: e.target.value })} />
            </Campo>
            <Campo etiqueta="Id de línea de compra (opcional)" htmlFor="cont-activo-detalle">
              <input id="cont-activo-detalle" className="cont-input" type="number" min="1" value={activo.id_detalle_compra}
                onChange={(e) => setActivo({ ...activo, id_detalle_compra: e.target.value })} />
            </Campo>
          </form>
        </Modal>
      )}

      {modal === 'depreciacion' && (
        <Modal
          titulo="Calcular depreciación"
          descripcion="Se genera un único asiento por mes con la cuota de todos los activos en uso."
          onCerrar={() => setModal(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setModal(null)}>Cancelar</button>
              <button type="submit" form="cont-form-depreciacion" className="cont-btn cont-btn-primary" disabled={guardando}>Calcular</button>
            </>
          }
        >
          <form id="cont-form-depreciacion" className="cont-form-grid" onSubmit={calcularDepreciacion}>
            <Campo etiqueta="Año" htmlFor="cont-dep-anio">
              <input id="cont-dep-anio" className="cont-input" type="number" min="2000" max="2100" required value={depreciacion.anio}
                onChange={(e) => setDepreciacion({ ...depreciacion, anio: e.target.value })} />
            </Campo>
            <Campo etiqueta="Mes" htmlFor="cont-dep-mes">
              <select id="cont-dep-mes" className="cont-select" value={depreciacion.mes}
                onChange={(e) => setDepreciacion({ ...depreciacion, mes: e.target.value })}>
                {MESES.map((mes, indice) => <option key={mes} value={indice + 1}>{mes}</option>)}
              </select>
            </Campo>
          </form>
        </Modal>
      )}

      {baja && (
        <Modal
          titulo="Dar de baja activo"
          descripcion={baja.descripcion}
          onCerrar={() => setBaja(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setBaja(null)}>Cancelar</button>
              <button type="button" className="cont-btn cont-btn-danger" disabled={guardando || !motivo.trim()} onClick={confirmarBaja}>Dar de baja</button>
            </>
          }
        >
          <Campo etiqueta="Motivo" htmlFor="cont-baja-motivo">
            <textarea id="cont-baja-motivo" className="cont-textarea" maxLength={200} value={motivo}
              onChange={(e) => setMotivo(e.target.value)} placeholder="Explique la baja del activo" />
          </Campo>
        </Modal>
      )}
    </div>
  )
}
