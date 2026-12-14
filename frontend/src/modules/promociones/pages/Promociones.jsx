import { useEffect, useState } from 'react'
import { asignarProductos, desactivarPromocion, listarPromociones, modificarPromocion, registrarPromocion, simularPromocion } from '../services/promocionesService.js'

const fmtBs = (valor) => new Intl.NumberFormat('es-BO', { style: 'currency', currency: 'BOB' }).format(Number(valor || 0))
const fmtPct = (valor) => (valor === null || valor === undefined ? '—' : `${Number(valor).toFixed(2)}%`)
const fmtNum = (valor) => (valor === null || valor === undefined ? '—' : String(valor))

export default function Promociones() {
  const [promociones, setPromociones] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mostrarFormulario, setMostrarFormulario] = useState(false)
  const [guardando, setGuardando] = useState(false)
  const [formError, setFormError] = useState('')
  const [form, setForm] = useState({ id_campana: '', nombre: '', tipo_descuento: 'Porcentaje', valor: '' })
  const [simulacionAbierta, setSimulacionAbierta] = useState(false)
  const [simulacion, setSimulacion] = useState([])
  const [simulacionTitulo, setSimulacionTitulo] = useState('')
  const [simulacionError, setSimulacionError] = useState('')
  const [simulando, setSimulando] = useState(null)

  const cargar = async () => {
    setCargando(true)
    setError('')
    try {
      const datos = await listarPromociones()
      setPromociones(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar las promociones.')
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
      await registrarPromocion(form)
      setForm({ id_campana: '', nombre: '', tipo_descuento: 'Porcentaje', valor: '' })
      setMostrarFormulario(false)
      await cargar()
    } catch (err) {
      setFormError(err.message || 'No se pudo registrar la promoción.')
    } finally {
      setGuardando(false)
    }
  }

  const simular = async (promocion) => {
    setSimulando(promocion.id_promocion)
    setSimulacionAbierta(true)
    setSimulacionTitulo(promocion.nombre || `Promoción ${promocion.id_promocion}`)
    setSimulacion([])
    setSimulacionError('')
    try {
      const datos = await simularPromocion(promocion.id_promocion)
      setSimulacion(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setSimulacionError(err.message || 'No se pudo generar la simulación.')
    } finally {
      setSimulando(null)
    }
  }

  const cerrarSimulacion = () => {
    setSimulacionAbierta(false)
    setSimulacion([])
    setSimulacionError('')
    setSimulacionTitulo('')
  }

  const desactivar = async (id) => {
    const motivo = prompt('Motivo de desactivación:')
    if (motivo === null || !motivo.trim()) return
    try {
      await desactivarPromocion(id, motivo)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo desactivar la promoción.')
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Promociones y descuentos</p>
          <h1>Promociones</h1>
          <p className="module-subtitle">Gestione las promociones y descuentos.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={() => setMostrarFormulario((v) => !v)}>
          {mostrarFormulario ? 'Cancelar' : 'Nueva promoción'}
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {mostrarFormulario && (
        <div className="card form-card" style={{ marginBottom: '20px' }}>
          <form onSubmit={guardar}>
            <div className="form-grid">
              <div className="form-group">
                <label htmlFor="id_campana">ID Campaña</label>
                <input id="id_campana" name="id_campana" type="number" value={form.id_campana} onChange={cambiarCampo} required />
              </div>
              <div className="form-group">
                <label htmlFor="nombre">Nombre</label>
                <input id="nombre" name="nombre" type="text" value={form.nombre} onChange={cambiarCampo} required maxLength={100} />
              </div>
              <div className="form-group">
                <label htmlFor="tipo_descuento">Tipo descuento</label>
                <select id="tipo_descuento" name="tipo_descuento" value={form.tipo_descuento} onChange={cambiarCampo}>
                  <option value="Porcentaje">Porcentaje</option>
                  <option value="Monto">Monto fijo</option>
                </select>
              </div>
              <div className="form-group">
                <label htmlFor="valor">Valor</label>
                <input id="valor" name="valor" type="number" step="0.01" value={form.valor} onChange={cambiarCampo} required />
              </div>
            </div>
            {formError && <div className="alert alert-error" role="alert" style={{ marginTop: '12px' }}>{formError}</div>}
            <div className="modal-actions">
              <button type="submit" className="btn btn-primary" disabled={guardando}>
                {guardando ? 'Guardando...' : 'Registrar promoción'}
              </button>
            </div>
          </form>
        </div>
      )}

      {simulacionAbierta && (
        <section className="card" style={{ marginBottom: '20px' }} aria-labelledby="simulacion-titulo">
          <div className="modal-header">
            <h2 id="simulacion-titulo">Simulación: {simulacionTitulo}</h2>
            <button type="button" className="btn btn-small btn-outline" onClick={cerrarSimulacion}>Cerrar</button>
          </div>
          {simulacionError && <div className="alert alert-error" role="alert">{simulacionError}</div>}
          {simulando ? (
            <div className="loading-state" role="status">Generando simulación...</div>
          ) : simulacion.length === 0 ? (
            <div className="empty-state">No hay productos en la cobertura de esta promoción.</div>
          ) : (
            <div className="card table-card">
              <div className="table-scroll">
                <table className="data-table">
                  <thead>
                    <tr>
                      <th scope="col">Producto</th>
                      <th scope="col">Marca</th>
                      <th scope="col">Presentación</th>
                      <th scope="col">Precio</th>
                      <th scope="col">Descuento</th>
                      <th scope="col">Final</th>
                      <th scope="col">Costo</th>
                      <th scope="col">Margen</th>
                      <th scope="col">Margen %</th>
                      <th scope="col">Aviso</th>
                    </tr>
                  </thead>
                  <tbody>
                    {simulacion.map((fila) => (
                      <tr key={fila.id_producto}>
                        <td>{fila.nombre}</td>
                        <td>{fmtNum(fila.marca)}</td>
                        <td>{fmtNum(fila.presentacion)}</td>
                        <td>{fmtBs(fila.precio_venta)}</td>
                        <td>{fmtBs(fila.descuento)}</td>
                        <td>{fmtBs(fila.precio_final)}</td>
                        <td>{fmtBs(fila.precio_costo)}</td>
                        <td>{fmtBs(fila.margen)}</td>
                        <td>{fmtPct(fila.margen_pct)}</td>
                        <td>{fila.advertencia ?? '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </section>
      )}

      {cargando ? (
        <div className="loading-state" role="status">Cargando promociones...</div>
      ) : promociones.length === 0 ? (
        <div className="empty-state">No hay promociones registradas.</div>
      ) : (
        <div className="card table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">ID</th>
                  <th scope="col">Nombre</th>
                  <th scope="col">Tipo descuento</th>
                  <th scope="col">Valor</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {promociones.map((p) => (
                  <tr key={p.id_promocion}>
                    <td>{p.id_promocion}</td>
                    <td>{p.nombre}</td>
                    <td>{p.tipo_descuento}</td>
                    <td>{p.valor}</td>
                    <td>{p.estado}</td>
                    <td>
                      <div className="cell-actions">
                        <button type="button" className="btn btn-small btn-outline" onClick={() => simular(p)} disabled={simulando !== null}>
                          {simulando === p.id_promocion ? 'Simulando...' : 'Simular'}
                        </button>
                        {p.estado !== 'Desactivada' && (
                          <button type="button" className="btn btn-small btn-danger" onClick={() => desactivar(p.id_promocion)}>Desactivar</button>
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