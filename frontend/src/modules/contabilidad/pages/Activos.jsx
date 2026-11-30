import { useEffect, useState } from 'react'
import {
  calcularDepreciacion,
  darDeBajaActivo,
  listarActivos,
  registrarActivo,
} from '../services/contabilidadService.js'
import { dinero, fechaCorta } from '../utils.js'

const NUEVO = { descripcion: '', costo: '', fecha_adquisicion: '', vida_util_meses: '60' }

function anioMesActual() {
  const hoy = new Date()
  return { anio: hoy.getFullYear(), mes: hoy.getMonth() + 1 }
}

export default function Activos() {
  const [activos, setActivos] = useState([])
  const [soloEnUso, setSoloEnUso] = useState(true)
  const [nuevo, setNuevo] = useState(NUEVO)
  const [depreciacion, setDepreciacion] = useState(anioMesActual)
  const [baja, setBaja] = useState(null)
  const [motivo, setMotivo] = useState('')
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mensaje, setMensaje] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    setCargando(true)
    listarActivos(soloEnUso)
      .then((datos) => { if (activo) setActivos(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar los activos.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [soloEnUso, recarga])

  async function registrar(event) {
    event.preventDefault()
    if (guardando) return
    setGuardando(true)
    setError('')
    setMensaje('')
    try {
      await registrarActivo({
        descripcion: nuevo.descripcion.trim(),
        costo: Number(nuevo.costo),
        fecha_adquisicion: nuevo.fecha_adquisicion,
        vida_util_meses: Number(nuevo.vida_util_meses),
      })
      setNuevo(NUEVO)
      setMensaje('Activo fijo registrado.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo registrar el activo.')
    } finally {
      setGuardando(false)
    }
  }

  async function calcular(event) {
    event.preventDefault()
    if (guardando) return
    setGuardando(true)
    setError('')
    setMensaje('')
    try {
      await calcularDepreciacion(Number(depreciacion.anio), Number(depreciacion.mes))
      setMensaje('Depreciación calculada y contabilizada.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo calcular la depreciación.')
    } finally {
      setGuardando(false)
    }
  }

  async function confirmarBaja(event) {
    event.preventDefault()
    if (guardando || !baja) return
    setGuardando(true)
    setError('')
    setMensaje('')
    try {
      await darDeBajaActivo(baja.id_activo, motivo.trim())
      setBaja(null)
      setMotivo('')
      setMensaje('Activo dado de baja.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo dar de baja el activo.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Activos fijos</h1>
          <p className="module-subtitle">Registre bienes durables y calcule su depreciación mensual.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <section className="card form-card">
        <h2>Nuevo activo</h2>
        <form onSubmit={registrar} className="form-grid">
          <div className="form-group">
            <label htmlFor="af-descripcion">Descripción</label>
            <input id="af-descripcion" type="text" maxLength={150} required value={nuevo.descripcion} onChange={(e) => setNuevo({ ...nuevo, descripcion: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="af-costo">Costo</label>
            <input id="af-costo" type="number" min="0.01" step="0.01" required value={nuevo.costo} onChange={(e) => setNuevo({ ...nuevo, costo: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="af-fecha">Fecha de adquisición</label>
            <input id="af-fecha" type="date" required value={nuevo.fecha_adquisicion} onChange={(e) => setNuevo({ ...nuevo, fecha_adquisicion: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="af-vida">Vida útil (meses)</label>
            <input id="af-vida" type="number" min="1" max="1200" required value={nuevo.vida_util_meses} onChange={(e) => setNuevo({ ...nuevo, vida_util_meses: e.target.value })} />
          </div>
          <div className="form-group">
            <button type="submit" className="btn btn-primary" disabled={guardando}>{guardando ? 'Guardando...' : 'Registrar'}</button>
          </div>
        </form>
      </section>

      <section className="card form-card">
        <h2>Calcular depreciación</h2>
        <form onSubmit={calcular} className="form-grid">
          <div className="form-group">
            <label htmlFor="dep-anio">Año</label>
            <input id="dep-anio" type="number" min="1900" max="2100" required value={depreciacion.anio} onChange={(e) => setDepreciacion({ ...depreciacion, anio: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="dep-mes">Mes</label>
            <input id="dep-mes" type="number" min="1" max="12" required value={depreciacion.mes} onChange={(e) => setDepreciacion({ ...depreciacion, mes: e.target.value })} />
          </div>
          <div className="form-group">
            <button type="submit" className="btn btn-outline" disabled={guardando}>Calcular y contabilizar</button>
          </div>
        </form>
      </section>

      <div className="toolbar">
        <div className="form-group">
          <label><input type="checkbox" checked={soloEnUso} onChange={(e) => setSoloEnUso(e.target.checked)} /> Solo activos en uso</label>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando activos...</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Descripción</th>
                  <th scope="col">Costo</th>
                  <th scope="col">Adquisición</th>
                  <th scope="col">Vida útil</th>
                  <th scope="col">Depreciación acumulada</th>
                  <th scope="col">Valor en libros</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {activos.length === 0 ? (
                  <tr><td colSpan={8}>No hay activos registrados.</td></tr>
                ) : activos.map((a) => (
                  <tr key={a.id_activo}>
                    <td>{a.descripcion}</td>
                    <td>{dinero(a.costo)}</td>
                    <td>{fechaCorta(a.fecha_adquisicion)}</td>
                    <td>{a.vida_util_meses} meses</td>
                    <td>{dinero(a.depreciacion_acumulada)}</td>
                    <td>{dinero(a.valor_en_libros)}</td>
                    <td>{a.estado}</td>
                    <td className="cell-actions">
                      {a.estado === 'EnUso' && (
                        <button type="button" className="btn btn-outline" onClick={() => { setBaja(a); setMotivo('') }} disabled={guardando}>Dar de baja</button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {baja && (
        <div role="dialog" aria-modal="true" style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>Dar de baja {baja.descripcion}</h2>
            <form onSubmit={confirmarBaja}>
              <div className="form-group">
                <label htmlFor="baja-motivo">Motivo</label>
                <input id="baja-motivo" type="text" maxLength={200} required value={motivo} onChange={(e) => setMotivo(e.target.value)} />
              </div>
              <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 12 }}>
                <button type="button" className="btn btn-outline" onClick={() => setBaja(null)} disabled={guardando}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>Confirmar</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  )
}
