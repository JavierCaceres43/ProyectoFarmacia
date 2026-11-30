import { Navigate, useLocation } from 'react-router-dom'
import { useAuth } from '../../../services/AuthProvider.jsx'

/**
 * Equivalente a RequireAuth pero acepta varias opciones (OR).
 * Se usa cuando el procedimiento almacenado admite más de un permiso.
 */
export default function RequirePermisoAny({ permisos, children }) {
  const { usuario, loading, tienePermiso } = useAuth()
  const location = useLocation()

  if (loading) return <div className="app-loading">Cargando sesión...</div>
  if (!usuario) return <Navigate to="/login" replace state={{ from: location }} />
  if (usuario.debe_cambiar_clave && location.pathname !== '/dashboard/seguridad/cambiar-contrasena') {
    return <Navigate to="/dashboard/seguridad/cambiar-contrasena" replace />
  }
  if (!permisos.some((permiso) => tienePermiso(permiso))) {
    return (
      <div className="module-page">
        <div className="module-header">
          <div>
            <p className="module-kicker">Acceso restringido</p>
            <h1>No tiene permiso para esta sección</h1>
          </div>
        </div>
        <div className="empty-state">Consulte con una administradora si necesita acceso.</div>
      </div>
    )
  }
  return children
}
