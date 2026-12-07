import RequireAuth from '../../components/RequireAuth.jsx'
import Historial from './pages/Historial.jsx'
import Parametros from './pages/Parametros.jsx'
import Respaldos from './pages/Respaldos.jsx'
import './administracion.css'
import '../seguridad-administracion.css'

const rutasAdministracion = [
  {
    path: 'administracion/historial',
    element: <RequireAuth permiso="HISTORIAL_VER"><Historial /></RequireAuth>,
  },
  {
    path: 'administracion/parametros',
    element: <RequireAuth permiso="PARAMETROS_GESTIONAR"><Parametros /></RequireAuth>,
  },
  {
    path: 'administracion/respaldos',
    element: <RequireAuth permiso="RESPALDO_GENERAR"><Respaldos /></RequireAuth>,
  },
]

export default rutasAdministracion
