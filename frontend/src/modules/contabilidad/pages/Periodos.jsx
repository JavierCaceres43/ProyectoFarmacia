import { useEffect, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { anioActual, MESES } from '../constantes.js'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { Aviso, Campo, Confirmar, Encabezado, Estado, Modal, Panel, Vacio } from '../components/Ui.jsx'

export default function Periodos() {
  const { tienePermiso } = useAuth()
  const puedeGestionar = tienePermiso('PERIODOS_GESTIONAR')
  const puedeContabilizar = tienePermiso('CONTABILIDAD_GESTIONAR')

  const [anio, setAnio] = useState(String(anioActual()))
  const [busquedaPeriodos, setBusquedaPeriodos] = useState('')
  const [busquedaErrores, setBusquedaErrores] = useState('')
  const [periodos, setPeriodos] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [confirmarCierre, setConfirmarCierre] = useState(null)
  const [reabrir, setReabrir] = useState(null)
  const [motivo, setMotivo] = useState('')
  const [pendientes, setPendientes] = useState(null)
  const [confirmarPendientes, setConfirmarPendientes] = useState(false)
  const [guardando, setGuardando] = useState(false)

  async function cargar() {
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.listarPeriodos({ anio })
      setPeriodos(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar los periodos.')
      setPeriodos([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [anio])

  async function cerrar() {
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.cerrarPeriodo(confirmarCierre.anio, confirmarCierre.mes)
      setConfirmarCierre(null)
      setAviso(`${MESES[confirmarCierre.mes - 1]} ${confirmarCierre.anio} cerrado correctamente.`)
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo cerrar el periodo.')
      setConfirmarCierre(null)
    } finally {
      setGuardando(false)
    }
  }

  async function confirmarReapertura() {
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.reabrirPeriodo(reabrir.anio, reabrir.mes, motivo)
      setReabrir(null)
      setMotivo('')
      setAviso('Periodo reabierto. La acción quedó registrada en el historial.')
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo reabrir el periodo.')
    } finally {
      setGuardando(false)
    }
  }

  async function generarPendientes() {
    setGuardando(true)
    setError('')
    setPendientes(null)
    try {
      const datos = await contabilidadApi.generarPendientes()
      setPendientes(datos || { resumen: {}, errores: [] })
      setAviso('Proceso de contabilización pendiente finalizado.')
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo generar los asientos pendientes.')
    } finally {
      setGuardando(false)
    }
  }

  const cerrados = periodos.filter((p) => p.estado === 'Cerrado').length
  const normalizar = (valor) => String(valor ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
  const textoPeriodos = normalizar(busquedaPeriodos.trim())
  const periodosFiltrados = !textoPeriodos ? periodos : periodos.filter((periodo) => normalizar(
    `${MESES[periodo.mes - 1] || periodo.mes} ${periodo.mes} ${periodo.anio} ${periodo.estado}`,
  ).includes(textoPeriodos))
  const textoErrores = normalizar(busquedaErrores.trim())
  const erroresFiltrados = !textoErrores
    ? (pendientes?.errores || [])
    : (pendientes?.errores || []).filter((fila) => normalizar(
      `${fila.tipo_origen} ${fila.id_origen} ${fila.mensaje}`,
    ).includes(textoErrores))

  return (
    <div className="cont-page">
      <Encabezado
        titulo="Periodos contables"
        descripcion="Cerrar un periodo exige que todas las operaciones del mes tengan asiento. Reabrirlo siempre requiere motivo."
        acciones={puedeContabilizar && (
          <button type="button" className="cont-btn cont-btn-ghost" disabled={guardando}
            onClick={() => setConfirmarPendientes(true)}>
            Generar asientos pendientes
          </button>
        )}
      />

      {error && <Aviso>{error}</Aviso>}
      {aviso && <Aviso tipo="ok">{aviso}</Aviso>}

      <div className="cont-kpis">
        <div className="cont-kpi"><span className="cont-kpi-label">Periodos listados</span><span className="cont-kpi-value">{periodos.length}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Abiertos</span><span className="cont-kpi-value">{periodos.length - cerrados}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Cerrados</span><span className="cont-kpi-value">{cerrados}</span></div>
      </div>

      <Panel titulo="Calendario contable" sinEspacio>
        <div className="cont-toolbar">
          <Campo etiqueta="Año" htmlFor="cont-periodo-anio">
            <input id="cont-periodo-anio" className="cont-input" type="number" min="2000" max="2100"
              value={anio} onChange={(e) => setAnio(e.target.value)} style={{ maxWidth: 150 }} />
          </Campo>
          <Campo etiqueta="Buscar" htmlFor="cont-periodo-buscar">
            <input id="cont-periodo-buscar" className="cont-input" type="search"
              value={busquedaPeriodos} onChange={(e) => setBusquedaPeriodos(e.target.value)}
              placeholder="Mes, año o estado" aria-label="Buscar en periodos contables" />
          </Campo>
        </div>
        <div className="cont-table-wrap">
          <table className="cont-table">
            <thead><tr><th>Mes</th><th>Año</th><th>Estado</th>{puedeGestionar && <th className="cont-right">Acción</th>}</tr></thead>
            <tbody>
              {!cargando && periodosFiltrados.length === 0 && (
                <tr><td colSpan={puedeGestionar ? 4 : 3}><Vacio>{busquedaPeriodos.trim() ? 'No hay periodos que coincidan con la búsqueda.' : 'No hay periodos para el año indicado.'}</Vacio></td></tr>
              )}
              {periodosFiltrados.map((periodo) => (
                <tr key={periodo.id_periodo}>
                  <td>{MESES[periodo.mes - 1] || periodo.mes}</td>
                  <td>{periodo.anio}</td>
                  <td><Estado valor={periodo.estado} /></td>
                  {puedeGestionar && (
                    <td className="cont-right">
                      {periodo.estado === 'Abierto' ? (
                        <button type="button" className="cont-btn cont-btn-danger cont-btn-small" disabled={guardando}
                          onClick={() => setConfirmarCierre(periodo)}>Cerrar</button>
                      ) : (
                        <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={guardando}
                          onClick={() => { setError(''); setReabrir(periodo); setMotivo('') }}>Reabrir</button>
                      )}
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Panel>

      {pendientes && (
        <Panel titulo="Resultado de contabilización" descripcion="Se muestran las operaciones que no pudieron generar asiento.">
          <div className="cont-kpis" style={{ marginBottom: 14 }}>
            <div className="cont-kpi"><span className="cont-kpi-label">Asientos generados</span><span className="cont-kpi-value">{pendientes.resumen?.asientos_generados ?? 0}</span></div>
            <div className="cont-kpi"><span className="cont-kpi-label">Con error</span><span className="cont-kpi-value">{pendientes.resumen?.con_error ?? 0}</span></div>
          </div>
          {(pendientes.errores || []).length === 0 ? (
            <Aviso tipo="ok">No quedaron operaciones pendientes con error.</Aviso>
          ) : (
            <>
              <div className="cont-toolbar">
                <Campo etiqueta="Buscar" htmlFor="cont-pendientes-buscar">
                  <input id="cont-pendientes-buscar" className="cont-input" type="search"
                    value={busquedaErrores} onChange={(e) => setBusquedaErrores(e.target.value)}
                    placeholder="Origen, id o motivo" aria-label="Buscar en errores de contabilización" />
                </Campo>
              </div>
              <div className="cont-table-wrap">
                <table className="cont-table">
                  <thead><tr><th>Origen</th><th>Id</th><th>Motivo</th></tr></thead>
                  <tbody>
                    {erroresFiltrados.length === 0 && (
                      <tr><td colSpan={3}><Vacio>No hay errores que coincidan con la búsqueda.</Vacio></td></tr>
                    )}
                    {erroresFiltrados.map((fila, indice) => (
                      <tr key={indice}><td>{fila.tipo_origen}</td><td>{fila.id_origen}</td><td>{fila.mensaje}</td></tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </>
          )}
        </Panel>
      )}

      {confirmarPendientes && (
        <Confirmar
          titulo="Generar asientos pendientes"
          mensaje="Este proceso contabilizará todas las operaciones pendientes. Puede tardar varios segundos y genera asientos auditados. ¿Desea continuar?"
          etiqueta="Generar"
          onCancelar={() => setConfirmarPendientes(false)}
          onConfirmar={() => { setConfirmarPendientes(false); generarPendientes() }}
        />
      )}

      {confirmarCierre && (
        <Confirmar
          titulo="Cerrar periodo"
          mensaje={`¿Cerrar ${MESES[confirmarCierre.mes - 1]} ${confirmarCierre.anio}? No se podrán generar asientos en ese mes hasta reabrirlo.`}
          etiqueta="Cerrar periodo"
          onCancelar={() => setConfirmarCierre(null)}
          onConfirmar={cerrar}
        />
      )}

      {reabrir && (
        <Modal
          titulo="Reabrir periodo"
          descripcion={`${MESES[reabrir.mes - 1]} ${reabrir.anio}`}
          onCerrar={() => setReabrir(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setReabrir(null)}>Cancelar</button>
              <button type="button" className="cont-btn cont-btn-primary" disabled={guardando || !motivo.trim()} onClick={confirmarReapertura}>Reabrir</button>
            </>
          }
        >
          <Campo etiqueta="Motivo" htmlFor="cont-periodo-motivo">
            <textarea id="cont-periodo-motivo" className="cont-textarea" maxLength={200} value={motivo}
              onChange={(e) => setMotivo(e.target.value)} placeholder="Explique por qué se reabre el periodo" />
          </Campo>
        </Modal>
      )}
    </div>
  )
}
