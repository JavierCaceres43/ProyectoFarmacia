import RequireAuth from '../../components/RequireAuth.jsx'
import Campanas from './pages/Campanas.jsx'
import Promociones from './pages/Promociones.jsx'
import HistorialCampanas from './pages/HistorialCampanas.jsx'
import ReporteDescuentos from './pages/ReporteDescuentos.jsx'

export default [
  {
    path: 'promociones/campanas',
    element: (
      <RequireAuth permiso="PROMOCIONES_GESTIONAR">
        <Campanas />
      </RequireAuth>
    ),
  },
  {
    path: 'promociones/promociones',
    element: (
      <RequireAuth permiso="PROMOCIONES_GESTIONAR">
        <Promociones />
      </RequireAuth>
    ),
  },
  {
    path: 'promociones/historial',
    element: (
      <RequireAuth permiso="PROMOCIONES_GESTIONAR">
        <HistorialCampanas />
      </RequireAuth>
    ),
  },
  {
    path: 'promociones/reporte-descuentos',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ReporteDescuentos />
      </RequireAuth>
    ),
  },
]
