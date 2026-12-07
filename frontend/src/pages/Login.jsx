import { useState } from 'react'
import { Link, Navigate, useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../services/AuthProvider.jsx'
import './login.css'

export default function Login() {
  const navigate = useNavigate()
  const location = useLocation()
  const { usuario, loading, login } = useAuth()
  const rutaSolicitada = location.state?.from
  const destino = rutaSolicitada?.pathname?.startsWith('/') && !rutaSolicitada.pathname.startsWith('//')
    ? `${rutaSolicitada.pathname}${rutaSolicitada.search || ''}${rutaSolicitada.hash || ''}`
    : '/dashboard'
  const [nombreUsuario, setNombreUsuario] = useState('')
  const [contrasena, setContrasena] = useState('')
  const [enviando, setEnviando] = useState(false)
  const [error, setError] = useState('')

  // Solo desarrollo: acceso rapido con el admin compartido del equipo.
  const devPassword = import.meta.env.DEV ? import.meta.env.VITE_DEV_ADMIN_PASSWORD : ''

  if (loading) return <div className="login-page"><div className="login-card">Cargando sesión...</div></div>
  if (usuario) return <Navigate to={usuario.debe_cambiar_clave ? '/dashboard/seguridad/cambiar-contrasena' : destino} replace />

  const handleSubmit = async (event) => {
    event.preventDefault()
    setError('')
    setEnviando(true)
    try {
      const sesion = await login(nombreUsuario, contrasena)
      navigate(sesion.usuario.debe_cambiar_clave ? '/dashboard/seguridad/cambiar-contrasena' : destino, { replace: true })
    } catch (err) {
      setError(err.message || 'No se pudo iniciar sesión')
    } finally {
      setEnviando(false)
    }
  }

  const entrarComoAdmin = async () => {
    setError('')
    setEnviando(true)
    try {
      const sesion = await login('admin', devPassword)
      navigate(sesion.usuario.debe_cambiar_clave ? '/dashboard/seguridad/cambiar-contrasena' : destino, { replace: true })
    } catch (err) {
      setError(err.message || 'No se pudo iniciar sesión')
    } finally {
      setEnviando(false)
    }
  }

  return (
    <main className="login-page login-page-branded">
      <div className="login-shell">
        <header className="login-brand">
          <img src="/logo.png" alt="" width="72" height="72" />
          <p>Farmacia <br />Maman</p>
        </header>
        <form className="login-card" aria-labelledby="login-title" onSubmit={handleSubmit}>
          <h1 id="login-title">Iniciar sesión</h1>
          <p className="login-sub">Accede con tu cuenta de la farmacia.</p>

          {error && <div className="alert alert-error" role="alert">{error}</div>}

          <div className="form-group">
            <label htmlFor="usuario">Usuario</label>
            <input id="usuario" type="text" placeholder="Ingrese su usuario" value={nombreUsuario}
              onChange={(event) => setNombreUsuario(event.target.value)} autoComplete="username" required maxLength={50} />
          </div>

          <div className="form-group">
            <label htmlFor="contrasena">Contraseña</label>
            <input id="contrasena" type="password" placeholder="Ingrese su contraseña" value={contrasena}
              onChange={(event) => setContrasena(event.target.value)} autoComplete="current-password" required maxLength={128} />
          </div>

          <button type="submit" className="btn btn-primary btn-block" disabled={enviando}>
            {enviando ? 'Ingresando...' : 'Ingresar'}
          </button>

          {devPassword && (
            <button type="button" className="btn btn-outline btn-block" onClick={entrarComoAdmin} disabled={enviando}>
              Entrar como admin (desarrollo)
            </button>
          )}

          <Link to="/" className="login-back"><span aria-hidden="true">← </span>Volver al inicio</Link>
        </form>
      </div>
    </main>
  )
}
