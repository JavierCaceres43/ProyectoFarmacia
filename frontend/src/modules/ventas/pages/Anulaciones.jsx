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
              <label htmlFor="id_venta">Venta confirmada</label>
              <select id="id_venta" value={idVenta} onChange={(e) => setIdVenta(e.target.value)} required>
                <option value="">Seleccione...</option>
                {ventas.map((venta) => (
                  <option key={venta.id_venta} value={venta.id_venta}>
                    #{venta.id_venta} · {venta.cliente || 'Sin cliente'} · Bs {venta.total}
                  </option>
                ))}
              </select>
            </div>
            <div className="form-group">
              <label>Autorizado por</label>
              <input value={usuario?.nombre || 'Usuario actual'} disabled readOnly />
            </div>
            <div className="form-group form-group-full">
              <label htmlFor="motivo">Motivo</label>
              <textarea
                id="motivo"
                value={motivo}
                onChange={(e) => setMotivo(e.target.value)}
                required
                maxLength={200}
                rows={3}
              />
            </div>
          </div>
          <div className="modal-actions">
            <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/ventas/listar', { state: { recargar: true } })}>
              Volver al listado
            </button>
            <button type="submit" className="btn btn-danger" disabled={guardando || !idVenta}>
              {guardando ? 'Anulando...' : 'Anular venta'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
