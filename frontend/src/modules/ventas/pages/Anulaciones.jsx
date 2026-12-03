import { useState } from 'react'
import { anularVenta } from '../services/ventasService.js'

export default function Anulaciones() {
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [form, setForm] = useState({ id_venta: '', motivo: '', tipo_efecto: 'Anulacion', id_sesion: '', id_autoriza: '' })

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
      const resultado = await anularVenta(Number(form.id_venta), {
        motivo: form.motivo,
        tipo_efecto: form.tipo_efecto,
        id_sesion: form.id_sesion ? Number(form.id_sesion) : null,
        id_autoriza: form.id_autoriza ? Number(form.id_autoriza) : null,
      })
      setExito(`Venta anulada. ID: ${resultado?.id_anulacion || '—'}`)
      setForm({ id_venta: '', motivo: '', tipo_efecto: 'Anulacion', id_sesion: '', id_autoriza: '' })
    } catch (err) {
      setError(err.message || 'No se pudo anular la venta.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Anulaciones</h1>
          <p className="module-subtitle">Anule ventas registradas.</p>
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
                <option value="Anulacion">Anulación</option>
                <option value="Devolucion">Devolución</option>
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="id_sesion">ID Sesión (opcional)</label>
              <input id="id_sesion" name="id_sesion" type="number" value={form.id_sesion} onChange={cambiarCampo} />
            </div>
            <div className="form-group">
              <label htmlFor="id_autoriza">ID Autorizador (opcional)</label>
              <input id="id_autoriza" name="id_autoriza" type="number" value={form.id_autoriza} onChange={cambiarCampo} />
            </div>
            <div className="form-group form-group-full">
              <label htmlFor="motivo">Motivo</label>
              <textarea id="motivo" name="motivo" value={form.motivo} onChange={cambiarCampo} required maxLength={200} rows={3} />
            </div>
          </div>
          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Anulando...' : 'Anular venta'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}