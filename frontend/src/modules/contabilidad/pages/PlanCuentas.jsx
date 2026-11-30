import { useEffect, useState } from 'react'
import { bloquearCuenta, listarCuentas, registrarCuenta } from '../services/contabilidadService.js'

export default function PlanCuentas() {
  const [cuentas, setCuentas] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mostrarFormulario, setMostrarFormulario] = useState(false)
  const [guardando, setGuardando] = useState(false)
  const [formError, setFormError] = useState('')
  const [form, setForm] = useState({ codigo: '', nombre: '', tipo: 'Activo', naturaleza: 'Deudora' })

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarCuentas()
      setCuentas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar las cuentas.')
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
      await registrarCuenta(form)
      setForm({ codigo: '', nombre: '', tipo: 'Activo', naturaleza: 'Deudora' })
      setMostrarFormulario(false)
      await cargar()
    } catch (err) {
      setFormError(err.message || 'No se pudo registrar la cuenta.')
    } finally {
      setGuardando(false)
    }
  }

  const bloquear = async (id) => {
    try {
      await bloquearCuenta(id)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo bloquear la cuenta.')
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Plan de cuentas</h1>
          <p className="module-subtitle">Consulte y gestione el plan de cuentas contables.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={() => setMostrarFormulario((v) => !v)}>
          {mostrarFormulario ? 'Cancelar' : 'Nueva cuenta'}
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {mostrarFormulario && (
        <div className="card form-card" style={{ marginBottom: '20px' }}>
          <form onSubmit={guardar}>
            <div className="form-grid">
              <div className="form-group">
                <label htmlFor="codigo">Código</label>
                <input id="codigo" name="codigo" type="text" value={form.codigo} onChange={cambiarCampo} required maxLength={20} />
              </div>
              <div className="form-group">
                <label htmlFor="nombre">Nombre</label>
                <input id="nombre" name="nombre" type="text" value={form.nombre} onChange={cambiarCampo} required maxLength={100} />
              </div>
              <div className="form-group">
                <label htmlFor="tipo">Tipo</label>
                <select id="tipo" name="tipo" value={form.tipo} onChange={cambiarCampo}>
                  <option value="Activo">Activo</option>
                  <option value="Pasivo">Pasivo</option>
                  <option value="Patrimonio">Patrimonio</option>
                  <option value="Ingreso">Ingreso</option>
                  <option value="Gasto">Gasto</option>
                </select>
              </div>
              <div className="form-group">
                <label htmlFor="naturaleza">Naturaleza</label>
                <select id="naturaleza" name="naturaleza" value={form.naturaleza} onChange={cambiarCampo}>
                  <option value="Deudora">Deudora</option>
                  <option value="Acreedora">Acreedora</option>
                </select>
              </div>
            </div>
            {formError && <div className="alert alert-error" role="alert" style={{ marginTop: '12px' }}>{formError}</div>}
            <div className="modal-actions">
              <button type="submit" className="btn btn-primary" disabled={guardando}>
                {guardando ? 'Guardando...' : 'Registrar cuenta'}
              </button>
            </div>
          </form>
        </div>
      )}

      {cargando ? (
        <div className="loading-state" role="status">Cargando cuentas...</div>
      ) : cuentas.length === 0 ? (
        <div className="empty-state">No hay cuentas registradas.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  {Object.keys(cuentas[0]).map((key) => (
                    <th key={key} scope="col">{key}</th>
                  ))}
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {cuentas.map((c, i) => (
                  <tr key={i}>
                    {Object.values(c).map((val, j) => (
                      <td key={j}>{val !== null && val !== undefined ? String(val) : '—'}</td>
                    ))}
                    <td>
                      <button type="button" className="btn btn-small btn-danger" onClick={() => bloquear(c.id_cuenta)}>Bloquear</button>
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