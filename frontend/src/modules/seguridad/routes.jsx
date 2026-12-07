import RequireAuth from '../../components/RequireAuth.jsx'
import CambiarContrasena from './pages/CambiarContrasena.jsx'
import DatosPersonales from './pages/DatosPersonales.jsx'
import RolesPermisos from './pages/RolesPermisos.jsx'
import Usuarios from './pages/Usuarios.jsx'
import './seguridad.css'
import '../seguridad-administracion.css'

const rutasSeguridad = [
  {
    path: 'seguridad/datos-personales',
    element: <RequireAuth><DatosPersonales /></RequireAuth>,
  },
  {
    path: 'seguridad/usuarios',
    element: <RequireAuth permiso="USUARIOS_GESTIONAR"><Usuarios /></RequireAuth>,
  },
  {
    path: 'seguridad/roles',
    element: <RequireAuth permiso="ROLES_GESTIONAR"><RolesPermisos /></RequireAuth>,
  },
  {
    path: 'seguridad/cambiar-contrasena',
    element: <RequireAuth><CambiarContrasena /></RequireAuth>,
  },
]

export default rutasSeguridad
