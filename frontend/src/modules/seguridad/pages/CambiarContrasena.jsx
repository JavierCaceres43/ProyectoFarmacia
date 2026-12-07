import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { authApi } from '../../../services/api.js'
import { useAuth } from '../../../services/AuthProvider.jsx'

export default function CambiarContrasena() {
  const navigate = useNavigate()
  const { aplicarSesion, usuario } = useAuth()
  const [actual, setActual] = useState('')
  const [nueva, setNueva] = useState('')
  const [confirmacion, setConfirmacion] = useState('')
  const [error, setError] = useState('')
  const [enviando, setEnviando] = useState(false)

  const handleSubmit = async (event) => {
    event.preventDefault()
    setError('')
    if (nueva !== confirmacion) {
      setError('La confirmación no coincide con la nueva contraseña.')
      return
    }
    setEnviando(true)
    try {
      const res = await authApi.cambiarContrasena(actual, nueva)
      aplicarSesion(res.data)
      navigate('/dashboard', { replace: true })
    } catch (err) {
      setError(err.message || 'No se pudo cambiar la contraseña')
    } finally {
      setEnviando(false)
    }
  }

  return (
    <div className="module-page module-page-narrow seguridad-module">
      <div className="module-header">
        <div>
          <p className="module-kicker">Seguridad</p>
          <h1>Cambiar contraseña</h1>
          <p className="module-subtitle">{usuario?.debe_cambiar_clave ? 'Debe establecer una nueva contraseña para continuar.' : 'Actualice la contraseña de su cuenta.'}</p>
        </div>
      </div>
      <form className="card form-card" onSubmit={handleSubmit}>
        {error && <div className="alert alert-error" role="alert">{error}</div>}
        <div className="form-group">
          <label htmlFor="actual">Contraseña actual</label>
          <input id="actual" type="password" value={actual} onChange={(event) => setActual(event.target.value)} autoComplete="current-password" required maxLength={128} />
        </div>
        <div className="form-group">
          <label htmlFor="nueva">Nueva contraseña</label>
          <input id="nueva" type="password" value={nueva} onChange={(event) => setNueva(event.target.value)} autoComplete="new-password" required minLength={8} maxLength={128} />
          <small className="field-help">Use entre 8 y 128 caracteres.</small>
        </div>
        <div className="form-group">
          <label htmlFor="confirmacion">Confirmar nueva contraseña</label>
          <input id="confirmacion" type="password" value={confirmacion} onChange={(event) => setConfirmacion(event.target.value)} autoComplete="new-password" required minLength={8} maxLength={128} />
        </div>
        <button className="btn btn-primary" type="submit" disabled={enviando}>{enviando ? 'Guardando...' : 'Cambiar contraseña'}</button>
      </form>
    </div>
  )
}
