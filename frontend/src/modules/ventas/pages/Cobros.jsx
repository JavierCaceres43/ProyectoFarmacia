import { useState } from 'react'
import { registrarCobro } from '../services/ventasService.js'

export default function Cobros() {
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [form, setForm] = useState({ id_venta: '', id_medio: '', monto: '', referencia: '' })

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
      const resultado = await registrarCobro({
        id_venta: Number(form.id_venta),
        id_medio: Number(form.id_medio),
        monto: Number(form.monto),
        referencia: form.referencia || null,
      })
      setExito(`Cobro registrado. ID: ${resultado?.id_cobro || '—'}`)
      setForm({ id_venta: '', id_medio: '', monto: '', referencia: '' })
    } catch (err) {
      setError(err.message || 'No se pudo registrar el cobro.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Cobros</h1>
          <p className="module-subtitle">Registre cobros de una venta pendiente.</p>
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
              <label htmlFor="id_medio">ID Medio de pago</label>
              <input id="id_medio" name="id_medio" type="number" value={form.id_medio} onChange={cambiarCampo} required />
            </div>
            <div className="form-group">
              <label htmlFor="monto">Monto</label>
              <input id="monto" name="monto" type="number" step="0.01" value={form.monto} onChange={cambiarCampo} required />
            </div>
            <div className="form-group">
              <label htmlFor="referencia">Referencia</label>
              <input id="referencia" name="referencia" type="text" value={form.referencia} onChange={cambiarCampo} />
            </div>
          </div>
          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Registrando...' : 'Registrar cobro'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
