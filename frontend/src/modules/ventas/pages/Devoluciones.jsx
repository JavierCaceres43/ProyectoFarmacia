import { useState } from 'react'
import { registrarDevolucion } from '../services/ventasService.js'

export default function Devoluciones() {
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [form, setForm] = useState({ id_venta: '', motivo: '', tipo_efecto: 'Devolucion' })

  const cambiarCampo = (e) => {
    const { name, value } = e.target
    setForm((actual) => ({ ...actual, [name]: value }))
    setError('')
  }

  const guardar = async (e) => {
    e.preventDefault()
    setGuardando(true)
    setError('')
    setExito('')
    try {
      const resultado = await registrarDevolucion(Number(form.id_venta), {
        motivo: form.motivo,
        tipo_efecto: form.tipo_efecto,
      })
      setExito(`Devolución registrada. ID: ${resultado?.id_devolucion || '—'}`)
      setForm({ id_venta: '', motivo: '', tipo_efecto: 'Devolucion' })
    } catch (err) {
      setError(err.message || 'No se pudo registrar la devolución.')
    } finally {
      setGuardando(false)
    }
  }

  const hayLineas = lineas.some((linea) => linea.incluida && Number(linea.cantidad) > 0)

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Devoluciones</h1>
          <p className="module-subtitle">Devuelva productos de una venta confirmada indicando cantidades y estado.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      <div className="card form-card">
        <form onSubmit={guardar}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="id_venta">ID Venta</label>
              <input id="id_venta" name="id_venta" type="number" value={form.id_venta} onChange={cambiarCampo} required />
            </div>
            <div className="form-group">
              <label htmlFor="tipo_efecto">Tipo efecto</label>
              <select id="tipo_efecto" name="tipo_efecto" value={form.tipo_efecto} onChange={cambiarCampo}>
                <option value="Devolucion">Devolución</option>
                <option value="Anulacion">Anulación</option>
              </select>
            </div>
            <div className="form-group form-group-full">
              <label htmlFor="motivo">Motivo</label>
              <textarea id="motivo" name="motivo" value={form.motivo} onChange={cambiarCampo} required maxLength={200} rows={3} />
            </div>
          </div>
          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Registrando...' : 'Registrar devolución'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
