import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { actualizarPerfil, obtenerPerfil } from '../services/seguridadService.js'

export default function DatosPersonales() {
  const [perfil, setPerfil] = useState(null)
  const [nombre, setNombre] = useState('')
  const [cargando, setCargando] = useState(true)
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    obtenerPerfil()
      .then((datos) => {
        if (!activo) return
        setPerfil(datos)
        setNombre(datos?.nombre || '')
      })
      .catch((err) => {
        if (activo) setError(err.message || 'No se pudo cargar el perfil.')
      })
      .finally(() => {
        if (activo) setCargando(false)
      })
    return () => { activo = false }
  }, [recarga])

  const guardar = async (event) => {
    event.preventDefault()
    setGuardando(true)
    setError('')
    setExito('')
    try {
      const datos = await actualizarPerfil(nombre)
      setNombre(nombre.trim())
      setPerfil((actual) => ({ ...actual, ...datos, nombre: nombre.trim() }))
      setExito('Los datos personales se guardaron correctamente.')
    } catch (err) {
      setError(err.message || 'No se pudieron guardar los datos personales.')
    } finally {
      setGuardando(false)
    }
  }

  const habilitado = String(perfil?.estado || '').toLowerCase() === 'habilitado'

  return (
    <div className="module-page seguridad-module">
      <div className="module-header">
        <div>
          <p className="module-kicker">Seguridad</p>
          <h1>Datos personales</h1>
          <p className="module-subtitle">Consulte y actualice la información de su cuenta.</p>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando datos personales...</div>
      ) : error && !perfil ? (
        <div className="alert alert-error" role="alert">
          <p>{error}</p>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() => {
              setCargando(true)
              setError('')
              setRecarga((valor) => valor + 1)
            }}
          >
            Reintentar
          </button>
        </div>
      ) : !perfil ? (
        <div className="empty-state">No se encontraron los datos del perfil.</div>
      ) : (
        <div className="profile-layout">
          <section className="card profile-summary" aria-labelledby="resumen-perfil">
            <div className="profile-avatar" aria-hidden="true">{String(perfil.nombre || 'U').charAt(0).toUpperCase()}</div>
            <h2 id="resumen-perfil">{perfil.nombre || 'Sin nombre'}</h2>
            <span className={`badge ${habilitado ? 'badge-success' : 'badge-danger'}`}>
              {perfil.estado || 'Sin estado'}
            </span>
            <dl className="detail-list">
              <div><dt>Usuario</dt><dd>{perfil.usuario || 'No disponible'}</dd></div>
              <div><dt>Rol</dt><dd>{perfil.rol || 'Sin rol asignado'}</dd></div>
              <div><dt>Estado</dt><dd>{perfil.estado || 'No disponible'}</dd></div>
            </dl>
          </section>

          <form className="card form-card" onSubmit={guardar}>
            <h2>Editar información</h2>
            {error && <div className="alert alert-error" role="alert">{error}</div>}
            {exito && <div className="alert alert-success" role="status">{exito}</div>}
            <div className="form-group">
              <label htmlFor="perfil-nombre">Nombre completo</label>
              <input
                id="perfil-nombre"
                type="text"
                value={nombre}
                onChange={(event) => {
                  setNombre(event.target.value)
                  setExito('')
                }}
                autoComplete="name"
                maxLength={100}
                required
              />
              <small className="field-help">Hasta 100 caracteres.</small>
            </div>
            <div className="profile-form-actions">
              <button type="submit" className="btn btn-primary" disabled={guardando}>
                {guardando ? 'Guardando...' : 'Guardar cambios'}
              </button>
              <Link className="btn btn-outline" to="/dashboard/seguridad/cambiar-contrasena">
                Cambiar contraseña
              </Link>
            </div>
          </form>
        </div>
      )}
    </div>
  )
}
