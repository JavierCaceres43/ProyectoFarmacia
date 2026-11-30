import { useEffect, useState } from 'react'
import { activarCampana, finalizarCampana, listarPromociones, registrarCampana } from '../services/promocionesService.js'

export default function Campanas() {
  const [campanas, setCampanas] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mostrarFormulario, setMostrarFormulario] = useState(false)
  const [guardando, setGuardando] = useState(false)
  const [formError, setFormError] = useState('')
  const [form, setForm] = useState({ nombre: '', tipo: 'Descuento', fecha_inicio: '', fecha_fin: '' })

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarPromociones()
      setCampanas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar las campañas.')
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => {
    let activo = true
    cargar().then(() => { if (!activo) return })
    return () => { activo = false }
  }, [])

  const cambiarCampo = (e) => {
    const { name, value } = e.target
    setForm((actual) => ({ ...actual, [name]: value }))
    setFormError('')
  }

  const guardar = async (e) => {
    e.preventDefault()
    setGuardando(true)
    setFormError('')
    try {
      await registrarCampana(form)
      setForm({ nombre: '', tipo: 'Descuento', fecha_inicio: '', fecha_fin: '' })
      setMostrarFormulario(false)
      await cargar()
    } catch (err) {
      setFormError(err.message || 'No se pudo registrar la campaña.')
    } finally {
      setGuardando(false)
    }
  }

  const activar = async (id) => {
    try {
      await activarCampana(id)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo activar la campaña.')
    }
  }

  const finalizar = async (id) => {
    const motivo = prompt('Motivo de finalización:')
    if (motivo === null) return
    try {
      await finalizarCampana(id, { desactivar: false, motivo })
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo finalizar la campaña.')
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Promociones y descuentos</p>
          <h1>Campañas</h1>
          <p className="module-subtitle">Gestione las campañas de promociones.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={() => setMostrarFormulario((v) => !v)}>
          {mostrarFormulario ? 'Cancelar' : 'Nueva campaña'}
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {mostrarFormulario && (
        <div className="card form-card" style={{ marginBottom: '20px' }}>
          <form onSubmit={guardar}>
            <div className="form-grid">
              <div className="form-group">
                <label htmlFor="nombre">Nombre</label>
                <input id="nombre" name="nombre" type="text" value={form.nombre} onChange={cambiarCampo} required maxLength={100} />
              </div>
              <div className="form-group">
                <label htmlFor="tipo">Tipo</label>
                <select id="tipo" name="tipo" value={form.tipo} onChange={cambiarCampo}>
                  <option value="Descuento">Descuento</option>
                  <option value="2x1">2x1</option>
                  <option value="Combo">Combo</option>
                </select>
              </div>
              <div className="form-group">
                <label htmlFor="fecha_inicio">Fecha inicio</label>
                <input id="fecha_inicio" name="fecha_inicio" type="date" value={form.fecha_inicio} onChange={cambiarCampo} required />
              </div>
              <div className="form-group">
                <label htmlFor="fecha_fin">Fecha fin</label>
                <input id="fecha_fin" name="fecha_fin" type="date" value={form.fecha_fin} onChange={cambiarCampo} required />
              </div>
            </div>
            {formError && <div className="alert alert-error" role="alert" style={{ marginTop: '12px' }}>{formError}</div>}
            <div className="modal-actions">
              <button type="submit" className="btn btn-primary" disabled={guardando}>
                {guardando ? 'Guardando...' : 'Registrar campaña'}
              </button>
            </div>
          </form>
        </div>
      )}

      {cargando ? (
        <div className="loading-state" role="status">Cargando campañas...</div>
      ) : campanas.length === 0 ? (
        <div className="empty-state">No hay campañas registradas.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">ID</th>
                  <th scope="col">Nombre</th>
                  <th scope="col">Tipo</th>
                  <th scope="col">Inicio</th>
                  <th scope="col">Fin</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {campanas.map((c) => (
                  <tr key={c.id_campana}>
                    <td>{c.id_campana}</td>
                    <td>{c.nombre}</td>
                    <td>{c.tipo}</td>
                    <td>{c.fecha_inicio ? new Date(c.fecha_inicio).toLocaleDateString() : '—'}</td>
                    <td>{c.fecha_fin ? new Date(c.fecha_fin).toLocaleDateString() : '—'}</td>
                    <td>{c.estado}</td>
                    <td>
                      <div className="cell-actions">
                        {c.estado !== 'Activa' && (
                          <button type="button" className="btn btn-small" onClick={() => activar(c.id_campana)}>Activar</button>
                        )}
                        {c.estado !== 'Finalizada' && (
                          <button type="button" className="btn btn-small btn-danger" onClick={() => finalizar(c.id_campana)}>Finalizar</button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}