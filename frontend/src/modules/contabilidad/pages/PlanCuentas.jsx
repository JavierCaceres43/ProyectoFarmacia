import { useEffect, useState } from 'react'
import { bloquearCuenta, listarCuentas, registrarCuenta } from '../services/contabilidadService.js'

const VACIO = { codigo: '', nombre: '', tipo: 'Activo', naturaleza: 'Deudora' }
const TIPOS = ['Activo', 'Pasivo', 'Patrimonio', 'Ingreso', 'Gasto']
const NATURALEZAS = ['Deudora', 'Acreedora']

export default function PlanCuentas() {
  const [cuentas, setCuentas] = useState([])
  const [nueva, setNueva] = useState(VACIO)
  const [mostrarBloqueadas, setMostrarBloqueadas] = useState(false)
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mensaje, setMensaje] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [accionId, setAccionId] = useState(null)
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    setCargando(true)
    listarCuentas(!mostrarBloqueadas)
      .then((datos) => { if (activo) setCuentas(Array.isArray(datos) ? datos : []) })
      .catch((err) => { if (activo) setError(err.message || 'No se pudo cargar el plan de cuentas.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [mostrarBloqueadas, recarga])

  async function registrar(event) {
    event.preventDefault()
    if (guardando) return
    setGuardando(true)
    setError('')
    setMensaje('')
    try {
      await registrarCuenta({
        codigo: nueva.codigo.trim(),
        nombre: nueva.nombre.trim(),
        tipo: nueva.tipo,
        naturaleza: nueva.naturaleza,
      })
      setNueva(VACIO)
      setMensaje('Cuenta contable registrada.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo registrar la cuenta.')
    } finally {
      setGuardando(false)
    }
  }

  async function bloquear(cuenta) {
    setAccionId(cuenta.id_cuenta)
    setError('')
    setMensaje('')
    try {
      await bloquearCuenta(cuenta.id_cuenta)
      setMensaje(`Cuenta ${cuenta.codigo} bloqueada.`)
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo bloquear la cuenta.')
    } finally {
      setAccionId(null)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Plan de cuentas</h1>
          <p className="module-subtitle">Catálogo de cuentas usado por los asientos y modelos.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <section className="card form-card">
        <h2>Nueva cuenta</h2>
        <form onSubmit={registrar} className="form-grid">
          <div className="form-group">
            <label htmlFor="pc-codigo">Código</label>
            <input id="pc-codigo" type="text" maxLength={20} required value={nueva.codigo} onChange={(e) => setNueva({ ...nueva, codigo: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="pc-nombre">Nombre</label>
            <input id="pc-nombre" type="text" maxLength={100} required value={nueva.nombre} onChange={(e) => setNueva({ ...nueva, nombre: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="pc-tipo">Tipo</label>
            <select id="pc-tipo" value={nueva.tipo} onChange={(e) => setNueva({ ...nueva, tipo: e.target.value })}>
              {TIPOS.map((tipo) => <option key={tipo} value={tipo}>{tipo}</option>)}
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="pc-naturaleza">Naturaleza</label>
            <select id="pc-naturaleza" value={nueva.naturaleza} onChange={(e) => setNueva({ ...nueva, naturaleza: e.target.value })}>
              {NATURALEZAS.map((naturaleza) => <option key={naturaleza} value={naturaleza}>{naturaleza}</option>)}
            </select>
          </div>
          <div className="form-group">
            <button type="submit" className="btn btn-primary" disabled={guardando}>{guardando ? 'Guardando...' : 'Registrar'}</button>
          </div>
        </form>
      </section>

      <div className="toolbar">
        <div className="form-group">
          <label><input type="checkbox" checked={mostrarBloqueadas} onChange={(e) => setMostrarBloqueadas(e.target.checked)} /> Mostrar bloqueadas</label>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando cuentas...</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Código</th>
                  <th scope="col">Nombre</th>
                  <th scope="col">Tipo</th>
                  <th scope="col">Naturaleza</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {cuentas.length === 0 ? (
                  <tr><td colSpan={6}>No hay cuentas para los filtros seleccionados.</td></tr>
                ) : cuentas.map((cuenta) => (
                  <tr key={cuenta.id_cuenta}>
                    <td>{cuenta.codigo}</td>
                    <td>{cuenta.nombre}</td>
                    <td>{cuenta.tipo}</td>
                    <td>{cuenta.naturaleza}</td>
                    <td>{cuenta.estado}</td>
                    <td className="cell-actions">
                      {cuenta.estado === 'Activa' && (
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() => bloquear(cuenta)}
                          disabled={accionId !== null}
                        >
                          {accionId === cuenta.id_cuenta ? 'Procesando...' : 'Bloquear'}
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
    </div>
  )
}
