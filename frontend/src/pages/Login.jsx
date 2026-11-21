import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import LogoMark from '../components/LogoMark.jsx'

export default function Login() {
  const navigate = useNavigate()
  const [usuario, setUsuario] = useState('')
  const [contrasena, setContrasena] = useState('')

  const handleSubmit = (event) => {
    event.preventDefault()
    // Todavía sin base de datos: cualquier credencial ingresa.
    navigate('/dashboard')
  }

  return (
    <div className="login-page">
      <form className="login-card" onSubmit={handleSubmit}>
        <div className="login-logo">
          <LogoMark size={48} />
        </div>
        <h2>Iniciar sesión</h2>
        <p className="login-sub">Sistema Farmacia</p>

        <div className="form-group">
          <label htmlFor="usuario">Usuario</label>
          <input
            id="usuario"
            type="text"
            placeholder="Ingrese su usuario"
            value={usuario}
            onChange={(event) => setUsuario(event.target.value)}
            autoComplete="username"
          />
        </div>

        <div className="form-group">
          <label htmlFor="contrasena">Contraseña</label>
          <input
            id="contrasena"
            type="password"
            placeholder="Ingrese su contraseña"
            value={contrasena}
            onChange={(event) => setContrasena(event.target.value)}
            autoComplete="current-password"
          />
        </div>

        <button type="submit" className="btn btn-primary btn-block">
          Ingresar
        </button>

        <Link to="/" className="login-back">
          Volver al inicio
        </Link>
      </form>
    </div>
  )
}
