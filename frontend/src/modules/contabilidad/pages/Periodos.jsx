import { useEffect, useState } from 'react'
import { cerrarPeriodo, listarPeriodos, reabrirPeriodo } from '../services/contabilidadService.js'

const MESES = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
]

export default function Periodos() {
  const [periodos, setPeriodos] = useState([])
  const [anio, setAnio] = useState('')
  const [reabrir, setReabrir] = useState(null)
  const [motivo, setMotivo] = useState('')
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mensaje, setMensaje] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [accionId, setAccionId] = useState(null)
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    setCargando(true)
    listarPeriodos(anio)
      .then((datos) => { if (activo) setPeriodos(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar los periodos.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [anio, recarga])

  async function cerrar(periodo) {
    setAccionId(periodo.id_periodo)
    setError('')
    setMensaje('')
    try {
      await cerrarPeriodo(periodo.anio, periodo.mes)
      setMensaje(`Periodo ${periodo.mes}/${periodo.anio} cerrado.`)
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo cerrar el periodo.')
    } finally {
      setAccionId(null)
    }
  }

  async function confirmarReapertura(event) {
    event.preventDefault()
    if (guardando || !reabrir) return
    setGuardando(true)
    setError('')
    setMensaje('')
    try {
      await reabrirPeriodo(reabrir.anio, reabrir.mes, motivo.trim())
      setReabrir(null)
      setMotivo('')
      setMensaje('Periodo reabierto.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo reabrir el periodo.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Periodos contables</h1>
          <p className="module-subtitle">Cierre y reapertura de los meses contabilizados.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="pe-anio">Año</label>
          <input
            id="pe-anio"
            type="number"
            min="1900"
            max="2100"
            placeholder="Todos"
            value={anio}
            onChange={(e) => setAnio(e.target.value)}
          />
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando periodos...</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Año</th>
                  <th scope="col">Mes</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {periodos.length === 0 ? (
                  <tr><td colSpan={4}>No hay periodos para el año seleccionado.</td></tr>
                ) : periodos.map((periodo) => (
                  <tr key={periodo.id_periodo}>
                    <td>{periodo.anio}</td>
                    <td>{MESES[periodo.mes - 1] || periodo.mes}</td>
                    <td>{periodo.estado}</td>
                    <td className="cell-actions">
                      {periodo.estado === 'Abierto' ? (
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() => cerrar(periodo)}
                          disabled={accionId !== null}
                        >
                          {accionId === periodo.id_periodo ? 'Procesando...' : 'Cerrar'}
                        </button>
                      ) : (
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() => { setReabrir(periodo); setMotivo('') }}
                          disabled={guardando}
                        >
                          Reabrir
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {reabrir && (
        <div role="dialog" aria-modal="true" style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>Reabrir {MESES[reabrir.mes - 1] || reabrir.mes} {reabrir.anio}</h2>
            <form onSubmit={confirmarReapertura}>
              <div className="form-group">
                <label htmlFor="pe-motivo">Motivo</label>
                <input id="pe-motivo" type="text" maxLength={200} required value={motivo} onChange={(e) => setMotivo(e.target.value)} />
              </div>
              <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 12 }}>
                <button type="button" className="btn btn-outline" onClick={() => setReabrir(null)} disabled={guardando}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>{guardando ? 'Guardando...' : 'Confirmar'}</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  )
}
